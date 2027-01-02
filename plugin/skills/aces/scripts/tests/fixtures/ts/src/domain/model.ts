// The domain: no framework, no adapter.
export interface Turn { role: "user" | "assistant"; text: string }
export const note = "import x from 'pydantic-ai'"; // a string, not an import
/* import { Bad } from "../adapters/openai"; (a comment, not an import) */
