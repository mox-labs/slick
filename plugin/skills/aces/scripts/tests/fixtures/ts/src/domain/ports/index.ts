import type { Turn } from "../model";
import { z } from "zod";
import type { Model } from "@ai-sdk/provider";
export interface ModelRuntime { call(turns: Turn[]): Promise<Turn> }
export const schema = z.object({}).strict();
