export function orangeHelmetDetails(rivalries: boolean): string {
  const straps =
    '<path d="M192 143L298 162L292 171L191 152Q185 148 192 143Z M220 226L266 256L261 264L216 235Z" fill="#F6F7F8"/>';
  if (!rivalries) return straps;
  return (
    straps +
    '<path d="M145 224Q173 236 216 240L211 250Q173 249 151 237Z" fill="#F6F7F8" stroke="#AAB0B8" stroke-width="1.5"/><path d="M179 235L180 239L185 237L182 241L185 244L181 244L179 248L178 244L173 245L176 241L173 238L178 239Z" fill="#C83803"/>'
  );
}

export function sleeveBandPath(y: number, interrupted: boolean): string {
  return interrupted
    ? 'M195 484 Q214 481 234 479 M321 479 Q343 481 363 484'
    : `M195 ${y} Q277 ${y - 11} 363 ${y}`;
}
