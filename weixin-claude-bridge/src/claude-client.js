/**
 * DeepSeek API 客户端（OpenAI 兼容格式）
 *
 * 支持 function calling：DeepSeek 可以调用本地工具在电脑上执行操作。
 * 流程：用户消息 → DeepSeek → 工具调用 → 本地执行 → 结果回传 → DeepSeek → 最终回复
 */

import OpenAI from "openai";
import { readFileSync } from "node:fs";
import {
  API_KEY,
  API_BASE_URL,
  MODEL,
  MAX_HISTORY_MESSAGES,
  MAX_TOKENS,
  SYSTEM_PROMPT,
} from "./config.js";
import { TOOLS, executeTool } from "./tools.js";

// ─── SDK 单例 ────────────────────────────────────────────────────────────
let client = null;

function getClient() {
  if (!client) {
    if (!API_KEY) {
      throw new Error(
        "未配置 API_KEY。请在 .env 文件中设置，或设置环境变量后重启。",
      );
    }
    client = new OpenAI({
      apiKey: API_KEY,
      baseURL: API_BASE_URL,
    });
  }
  return client;
}

// ─── 对话历史（按 conversationId 分桶）──────────────────────────────────
const conversations = new Map();

function getHistory(conversationId) {
  const msgs = conversations.get(conversationId) ?? [];
  if (msgs.length > MAX_HISTORY_MESSAGES) {
    const trimmed = msgs.slice(-MAX_HISTORY_MESSAGES);
    conversations.set(conversationId, trimmed);
    return trimmed;
  }
  return msgs;
}

function appendToHistory(conversationId, message) {
  const msgs = conversations.get(conversationId) ?? [];
  msgs.push(message);
  if (msgs.length > MAX_HISTORY_MESSAGES + 20) {
    conversations.set(conversationId, msgs.slice(-MAX_HISTORY_MESSAGES));
  } else {
    conversations.set(conversationId, msgs);
  }
}

export function clearConversation(conversationId) {
  conversations.delete(conversationId);
}

// ─── 构建用户消息（含媒体附件）──────────────────────────────────────────
function buildUserMessage(text, media) {
  const content = [];

  if (media?.filePath) {
    const { filePath, mimeType, type } = media;
    // 图片 → base64 data URL（DeepSeek V4 支持图片理解）
    if (mimeType?.startsWith("image/")) {
      try {
        const buf = readFileSync(filePath);
        const b64 = buf.toString("base64");
        content.push({
          type: "image_url",
          image_url: { url: `data:${mimeType};base64,${b64}` },
        });
      } catch (err) {
        content.push({
          type: "text",
          text: `[图片读取失败: ${err.message}]\n\n`,
        });
      }
    } else {
      // 非图片媒体 → 文字描述，让模型知道有文件可用
      const labels = { image: "一张图片", video: "一个视频", audio: "一段语音", file: "一个文件" };
      content.push({
        type: "text",
        text: `[用户发送了${labels[type] || "媒体文件"}，文件路径: ${filePath}，MIME: ${mimeType}]\n\n`,
      });
    }
  }

  content.push({ type: "text", text: text?.trim() || "（空消息）" });
  return content.length === 1 && content[0].type === "text"
    ? content[0].text
    : content;
}

// ─── 核心：带 function calling 的对话 ────────────────────────────────────

const MAX_TOOL_ROUNDS = 8; // 最多 8 轮工具调用，防止死循环

/**
 * 给 DeepSeek 发消息，自动处理工具调用循环。
 *
 * @param {object} params
 * @param {string} params.conversationId
 * @param {string} params.text
 * @param {object} [params.media]
 * @param {function} [params.onToolCall] - 工具调用回调 (name, args, result) => void
 * @returns {Promise<{text: string}>}
 */
export async function chat({ conversationId, text, media, onToolCall }) {
  const openai = getClient();
  const model = MODEL;

  // 历史消息
  const history = getHistory(conversationId);

  // 当前用户消息
  const userContent = buildUserMessage(text, media);
  const userMsg = { role: "user", content: userContent };

  // 消息列表：system + history + current
  const messages = [
    { role: "system", content: SYSTEM_PROMPT },
    ...history,
    userMsg,
  ];

  // 保存用户消息到历史
  appendToHistory(conversationId, userMsg);

  try {
    // ── 工具调用循环 ──
    for (let round = 0; round < MAX_TOOL_ROUNDS; round++) {
      const response = await openai.chat.completions.create({
        model,
        max_tokens: MAX_TOKENS,
        messages,
        tools: TOOLS,
        tool_choice: "auto",
      });

      const choice = response.choices?.[0];
      const msg = choice?.message;

      // 有 tool_calls → 执行工具
      if (msg?.tool_calls?.length) {
        // 把 assistant 的 tool_calls 消息加入上下文
        messages.push({
          role: "assistant",
          content: msg.content || null,
          tool_calls: msg.tool_calls,
        });

        // 逐个执行工具
        for (const tc of msg.tool_calls) {
          const fnName = tc.function.name;
          let fnArgs;
          try {
            fnArgs = JSON.parse(tc.function.arguments || "{}");
          } catch {
            fnArgs = {};
          }

          console.log(`  🔧 ${fnName}(${JSON.stringify(fnArgs).slice(0, 80)})`);

          const startTime = Date.now();
          const result = executeTool(fnName, fnArgs);
          const elapsed = ((Date.now() - startTime) / 1000).toFixed(1);

          console.log(`     ⏱ ${elapsed}s → ${result.slice(0, 80)}${result.length > 80 ? "…" : ""}`);

          onToolCall?.(fnName, fnArgs, result);

          // 工具结果加入上下文
          messages.push({
            role: "tool",
            tool_call_id: tc.id,
            content: result,
          });
        }

        // 继续下一轮，让模型消化工具结果
        continue;
      }

      // 没有 tool_calls → 正常文本回复
      const replyText =
        msg?.content
          ?.trim() ||
        choice?.finish_reason === "stop"
          ? "（完成）"
          : "";

      if (replyText) {
        appendToHistory(conversationId, {
          role: "assistant",
          content: replyText,
        });
      }

      return { text: replyText || "（无回复）" };
    }

    // 超过最大工具调用轮数
    return { text: "⚠️ 操作步骤过多，已中止。请简化你的请求后重试。" };
  } catch (err) {
    const status = err.status || err.response?.status;
    if (status === 401 || status === 403) {
      throw new Error(`API 认证失败 (${status})：请检查 API_KEY`);
    }
    if (status === 429) {
      throw new Error(`API 频率限制 (429)：请稍后再试`);
    }
    if (status >= 500) {
      throw new Error(`API 服务器错误 (${status})：请稍后重试`);
    }
    if (err.code === "ENOTFOUND" || err.code === "ECONNREFUSED") {
      throw new Error(`无法连接 API 服务器: ${API_BASE_URL}`);
    }
    throw err;
  }
}

// ─── 健康检查 ────────────────────────────────────────────────────────────
export async function verifyApiKey() {
  try {
    const openai = getClient();
    await openai.chat.completions.create({
      model: MODEL,
      max_tokens: 1,
      messages: [
        { role: "user", content: "ping" },
      ],
    });
    return true;
  } catch (err) {
    const status = err.status || err.response?.status;
    if (status === 401 || status === 403) {
      console.error("❌ API Key 无效，请检查 .env 中的 API_KEY");
    } else {
      console.error(`⚠️  API 连通性测试失败: ${err.message}`);
    }
    return false;
  }
}
