// Calls to a local Ollama server.

const OLLAMA = process.env.OLLAMA_HOST ?? 'http://localhost:11434';

export async function chat(
  model: string,
  system: string,
  user: string,
  options: Record<string, number>,
  think = false,
  format?: object
): Promise<{ content: string; seconds: number }> {
  const started = Date.now();
  const response = await fetch(`${OLLAMA}/api/chat`, {
    method: 'POST',
    body: JSON.stringify({
      model,
      stream: false,
      think,
      ...(format ? { format } : {}),
      options,
      messages: [
        { role: 'system', content: system },
        { role: 'user', content: user },
      ],
    }),
  });
  if (!response.ok) throw new Error(`${response.status} ${await response.text()}`);
  const body = (await response.json()) as { message: { content: string } };
  return { content: body.message.content, seconds: (Date.now() - started) / 1000 };
}

/** Throws unless the model is installed and, for `name@digest`, is that exact version. */
export async function checkInstalled(model: string): Promise<void> {
  const [name, digest = ''] = model.split('@');
  const response = await fetch(`${OLLAMA}/api/tags`);
  if (!response.ok) throw new Error(`${response.status} ${await response.text()}`);
  const { models } = (await response.json()) as { models: { name: string; digest: string }[] };
  const installed = models.find((entry) => entry.name === name);
  if (!installed) throw new Error(`${name} is not installed`);
  if (!installed.digest.startsWith(digest)) {
    throw new Error(`${name} is ${installed.digest.slice(0, 12)}, expected ${digest}`);
  }
}
