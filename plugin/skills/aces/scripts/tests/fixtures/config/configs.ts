import { z } from "zod";
export const ClosedConfig = z.object({ x: z.number() }).strict();
export const OpenConfig = z.object({ x: z.number() });
export const LooseConfig = z
  .object({ x: z.number() })
  .passthrough();
