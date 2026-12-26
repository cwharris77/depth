import { describe, expect, it } from 'vitest';

import { checkSubscription, cliVersion, hostedChat, isHosted, type Run } from './hosted';

const schema = { type: 'object' };
const claudeReply = (extra = {}) =>
  JSON.stringify({ type: 'result', is_error: false, structured_output: { ok: true }, ...extra });
const events = (...items: object[]) =>
  items.map((item) => JSON.stringify({ type: 'item.completed', item })).join('\n');
const message = (text: string) => ({ type: 'agent_message', text });

/** Answers every command with one result and records how it was called. */
function fake(stdout: string, code = 0) {
  const calls: Parameters<Run>[] = [];
  const run: Run = async (...call) => {
    calls.push(call);
    return { code, stdout, stderr: 'the reason' };
  };
  return { run, calls };
}

describe('isHosted', () => {
  it('tells CLI models from local ones', () => {
    expect(isHosted('claude:opus')).toBe(true);
    expect(isHosted('codex:gpt')).toBe(true);
    expect(isHosted('qwen3.8:27b-mlx')).toBe(false);
  });
});

describe('hostedChat', () => {
  it('returns the structured reply from Claude', async () => {
    const { run, calls } = fake(claudeReply());
    const { content } = await hostedChat('claude:opus', 'SYS', 'USER', schema, run);
    expect(JSON.parse(content)).toEqual({ ok: true });
    const [command, args, options] = calls[0];
    expect(command).toBe('claude');
    expect(args).toEqual(expect.arrayContaining(['--model', 'opus', '--system-prompt', 'SYS']));
    expect(options.input).toBe('USER');
  });

  it('returns the last message from Codex and sends the system text first', async () => {
    const { run, calls } = fake(events(message('draft'), message('{"ok": true}')));
    const { content } = await hostedChat('codex:gpt', 'SYS', 'USER', schema, run);
    expect(content).toBe('{"ok": true}');
    expect(calls[0][2].input).toBe('SYS\n\nUSER');
  });

  it('asks Codex to reason, since it defaults to none without the user config', async () => {
    const { run, calls } = fake(events(message('{}')));
    await hostedChat('codex:gpt', '', '', schema, run);
    expect(calls[0][1]).toContain('model_reasoning_effort="high"');
  });

  it('ignores a Codex warning when the turn still succeeds', async () => {
    const { run } = fake(events({ type: 'error', message: 'slow' }, message('{}')));
    await expect(hostedChat('codex:gpt', '', '', schema, run)).resolves.toBeDefined();
  });

  it.each(['claude:opus', 'codex:gpt'])('never passes API credentials to %s', async (model) => {
    const { run, calls } = fake(model.startsWith('claude') ? claudeReply() : events(message('{}')));
    const env = {
      PATH: '/bin',
      ANTHROPIC_API_KEY: 'x',
      ANTHROPIC_BASE_URL: 'x',
      CLAUDE_CODE_USE_BEDROCK: '1',
      OPENAI_API_KEY: 'x',
      CODEX_API_KEY: 'x',
    } as unknown as NodeJS.ProcessEnv;
    await hostedChat(model, 'SYS', 'USER', schema, run, env);
    expect(calls[0][2].env).toEqual({ PATH: '/bin' });
  });

  it.each(['claude:opus', 'codex:gpt'])('stops when %s exits with an error', async (model) => {
    await expect(hostedChat(model, '', '', schema, fake('', 1).run)).rejects.toThrow('the reason');
  });

  it.each([
    ['an error result', claudeReply({ is_error: true, result: 'limit reached' })],
    ['no structured output', claudeReply({ structured_output: undefined })],
    ['text that is not JSON', 'Please log in'],
  ])('stops when Claude returns %s', async (_, stdout) => {
    await expect(hostedChat('claude:opus', '', '', schema, fake(stdout).run)).rejects.toThrow();
  });

  it.each([
    ['prose', events(message('Looks fine to me'))],
    ['no message', events({ type: 'reasoning' })],
    ['a command', events({ type: 'command_execution' }, message('{}'))],
    ['a web search', events({ type: 'web_search' }, message('{}'))],
  ])('stops when Codex returns %s', async (_, stdout) => {
    await expect(hostedChat('codex:gpt', '', '', schema, fake(stdout).run)).rejects.toThrow();
  });
});

describe('checkSubscription', () => {
  it('accepts subscription logins', async () => {
    const claude = JSON.stringify({ loggedIn: true, authMethod: 'claude.ai' });
    await expect(checkSubscription('claude:opus', fake(claude).run)).resolves.toBeUndefined();
    const codex = fake('Logged in using ChatGPT').run;
    await expect(checkSubscription('codex:gpt', codex)).resolves.toBeUndefined();
  });

  it('refuses an API key login', async () => {
    const claude = JSON.stringify({ loggedIn: true, authMethod: 'api_key' });
    await expect(checkSubscription('claude:opus', fake(claude).run)).rejects.toThrow();
    const codex = fake('Logged in using an API key').run;
    await expect(checkSubscription('codex:gpt', codex)).rejects.toThrow();
  });
});

describe('cliVersion', () => {
  it('reads the version of the CLI behind a model', async () => {
    const { run, calls } = fake('2.1.336 (Claude Code)\n');
    expect(await cliVersion('claude:opus', run)).toBe('2.1.336 (Claude Code)');
    expect(calls[0].slice(0, 2)).toEqual(['claude', ['--version']]);
  });
});
