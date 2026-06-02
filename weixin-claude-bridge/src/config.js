import "dotenv/config";
import { readFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

// ---------------------------------------------------------------------------
// API 配置 — 支持 DeepSeek / OpenAI 兼容 API
// ---------------------------------------------------------------------------

/** API Key（必需） */
export const API_KEY =
  process.env.API_KEY?.trim() ||
  process.env.ANTHROPIC_API_KEY?.trim() ||
  process.env.OPENAI_API_KEY?.trim();

/** API Base URL — 默认走 DeepSeek */
export const API_BASE_URL =
  process.env.API_BASE_URL?.trim() ||
  process.env.ANTHROPIC_BASE_URL?.trim() ||
  process.env.OPENAI_BASE_URL?.trim() ||
  "https://api.deepseek.com";

/** 模型名称 */
export const MODEL =
  process.env.MODEL?.trim() ||
  process.env.CLAUDE_MODEL?.trim() ||
  "deepseek-chat";

/** 每个用户保留的历史消息条数 */
export const MAX_HISTORY_MESSAGES = parseInt(
  process.env.MAX_HISTORY || process.env.CLAUDE_MAX_HISTORY || "20",
  10,
);

/** 最大输出 token 数 */
export const MAX_TOKENS = parseInt(
  process.env.MAX_TOKENS || process.env.CLAUDE_MAX_TOKENS || "4096",
  10,
);

/** System prompt */
export const SYSTEM_PROMPT = loadSystemPrompt();

function loadSystemPrompt() {
  const filePath =
    process.env.SYSTEM_PROMPT_FILE?.trim() ||
    process.env.CLAUDE_SYSTEM_PROMPT_FILE?.trim() ||
    join(homedir(), ".weixin-claude-system-prompt.txt");
  try {
    return readFileSync(filePath, "utf-8").trim();
  } catch {
    // 文件不存在，用环境变量或默认值
  }
  return (
    process.env.SYSTEM_PROMPT?.trim() ||
    process.env.CLAUDE_SYSTEM_PROMPT?.trim() ||
    [
      "你是一个运行在微信里的 AI 助手。",
      "用户通过微信给你发消息，你通过这个通道回复。",
      "",
      "规则：",
      "- 用中文回复，除非用户用其他语言",
      "- 回复简洁清晰，适合在手机微信中阅读",
      "- 如果用户要求执行操作、搜索信息、分析数据，尽你所能完成",
      "- 你可以使用 Markdown 格式，但注意微信可能不支持复杂渲染",
      "- 如果问题超出你的能力范围，诚实告知",
    ].join("\n")
  );
}

// ---------------------------------------------------------------------------
// 存储路径（与 weixin-agent-sdk 共用）
// ---------------------------------------------------------------------------
export const STATE_DIR =
  process.env.WEIXIN_STATE_DIR?.trim() ||
  join(homedir(), ".openclaw");
