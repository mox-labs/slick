import OpenAI from "openai";
import { ModelRuntime } from "../domain/ports";
export * from "../domain/model";
const lazy = () => import("./helpers.js");
const legacy = require("node:fs");
export class OpenAIRuntime implements ModelRuntime { async call() { return { role: "assistant", text: "" } as const } }
