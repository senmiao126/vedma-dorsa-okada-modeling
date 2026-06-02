/**
 * Claude Agent — 实现 weixin-agent-sdk 的 Agent 接口
 *
 * weixin-agent-sdk 调用 `agent.chat(request)` 来处理每条消息。
 * 我们需要：
 *   1. 把微信消息转发给 Claude API
 *   2. 维护每个微信用户独立的对话上下文
 *   3. 支持 /clear 指令清除上下文
 *   4. 处理媒体消息（图片、文件等）
 */

import { chat, clearConversation } from "./claude-client.js";

// ---------------------------------------------------------------------------
// 斜杠指令处理
// ---------------------------------------------------------------------------

const SLASH_COMMANDS = {
  "/clear": "清除当前对话的上下文，重新开始对话。",
  "/status": "查看当前模型和配置状态。",
  "/model": "查看当前使用的模型名称。",
  "/help": "显示可用指令列表。",
};

async function handleSlashCommand(command, args, conversationId, deps) {
  switch (command) {
    case "/clear": {
      clearConversation(conversationId);
      return "✅ 对话上下文已清除，现在开始新的对话。";
    }

    case "/status": {
      const { MODEL, API_BASE_URL, MAX_HISTORY_MESSAGES, MAX_TOKENS } =
        await import("./config.js");
      return [
        "📊 当前状态",
        `模型: ${MODEL}`,
        `历史消息数: ${MAX_HISTORY_MESSAGES} 条`,
        `最大输出: ${MAX_TOKENS} tokens`,
        `API 地址: ${API_BASE_URL}`,
      ].join("\n");
    }

    case "/model": {
      const { MODEL } = await import("./config.js");
      return `当前模型: ${MODEL}`;
    }

    case "/help": {
      return [
        "📋 可用指令",
        ...Object.entries(SLASH_COMMANDS).map(
          ([cmd, desc]) => `${cmd} — ${desc}`,
        ),
      ].join("\n");
    }

    default:
      return null; // 不是斜杠指令，交给 Claude 处理
  }
}

// ---------------------------------------------------------------------------
// Agent 实现
// ---------------------------------------------------------------------------

/**
 * 创建 Claude Agent 实例。
 *
 * @param {object} [opts]
 * @param {function} [opts.onMessage]  - 收到新消息时的回调
 * @param {function} [opts.onReply]    - 发送回复时的回调
 * @param {function} [opts.onError]    - 出错时的回调
 * @returns {object} Agent 对象，可直接传给 weixin-agent-sdk 的 start()
 */
export function createClaudeAgent(opts = {}) {
  const { onMessage, onReply, onError } = opts;

  return {
    /**
     * 处理一条微信消息。
     *
     * @param {object} request
     * @param {string} request.conversationId - 微信用户唯一 ID（如 xxx@im.wechat）
     * @param {string} request.text           - 消息文本
     * @param {object} [request.media]        - 媒体附件
     * @param {string} request.media.type     - "image" | "video" | "file" | "audio"
     * @param {string} request.media.filePath - 本地文件路径
     * @param {string} request.media.mimeType - MIME 类型
     * @returns {Promise<{text: string, media?: {url: string}}>}
     */
    chat: async (request) => {
      const { conversationId, text, media } = request;
      const displayId = conversationId.slice(-12); // 截短显示

      // 回调
      onMessage?.(conversationId, text, media);

      console.log(
        `📩 [${new Date().toLocaleTimeString()}] ${displayId}: ${text?.slice(0, 50) || "[媒体]"}${media ? ` (${media.type})` : ""}`,
      );

      // ---- 斜杠指令优先 ----
      if (text?.startsWith("/")) {
        const spaceIdx = text.indexOf(" ");
        const cmd = spaceIdx === -1 ? text : text.slice(0, spaceIdx);
        const args = spaceIdx === -1 ? "" : text.slice(spaceIdx + 1);

        const slashReply = await handleSlashCommand(
          cmd,
          args,
          conversationId,
          {},
        );
        if (slashReply !== null) {
          console.log(`  ⚡ 指令处理: ${cmd}`);
          onReply?.(conversationId, slashReply);
          return { text: slashReply };
        }
      }

      // ---- 调用 DeepSeek API（自动触发工具调用） ----
      const startTime = Date.now();
      const toolCalls = []; // 记录本轮所有工具调用
      try {
        console.log(`  🤔 思考中...`);

        const result = await chat({
          conversationId,
          text: text || "",
          media,
          onToolCall: (name, args, toolResult) => {
            toolCalls.push({ name, args, result: toolResult });
          },
        });

        const elapsed = ((Date.now() - startTime) / 1000).toFixed(1);
        const toolInfo =
          toolCalls.length > 0
            ? ` [${toolCalls.length}个工具: ${toolCalls.map((t) => t.name).join(", ")}]`
            : "";
        console.log(
          `  ✅ 回复 (${elapsed}s)${toolInfo}: ${result.text.slice(0, 80)}${result.text.length > 80 ? "…" : ""}`,
        );

        onReply?.(conversationId, result.text);
        return result;
      } catch (err) {
        console.error(`  ❌ Claude 调用失败: ${err.message}`);
        onError?.(conversationId, err);

        // 友好的错误消息返回给用户
        const errorMsg =
          err.message?.includes("API Key") || err.message?.includes("认证")
            ? "⚠️ AI 服务配置错误，请联系管理员检查 API Key。"
            : err.message?.includes("频率限制")
              ? "⚠️ AI 服务繁忙，请稍后再试。"
              : `⚠️ AI 服务暂时不可用: ${err.message.slice(0, 100)}`;

        return { text: errorMsg };
      }
    },

    /**
     * 清除某个用户的对话上下文（SDK 在用户执行 /clear 时自动调用）。
     */
    clearSession: (conversationId) => {
      clearConversation(conversationId);
      console.log(`🧹 已清除 ${conversationId.slice(-12)} 的对话上下文`);
    },
  };
}
