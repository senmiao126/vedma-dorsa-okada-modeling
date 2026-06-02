#!/usr/bin/env node

/**
 * weixin-claude-bridge
 * ─────────────────────────────────────────────────
 * 微信 ← iLink Bot API → DeepSeek V4 Flash
 *
 * 基于 weixin-agent-sdk 协议，接入 DeepSeek API。
 *
 * 用法:
 *   node src/index.js             启动桥接（自动复用已保存的登录态）
 *   node src/index.js --login     强制重新扫码登录
 *   node src/index.js --logout    清除登录态
 */

import "dotenv/config";
import { login, logout, start, isLoggedIn } from "weixin-agent-sdk";
import { createClaudeAgent } from "./agent.js";
import { verifyApiKey } from "./claude-client.js";
import { API_KEY, MODEL } from "./config.js";

// ─── 命令行参数 ──────────────────────────────────────────────────────────
const args = process.argv.slice(2);
const forceLogin = args.includes("--login");
const doLogout = args.includes("--logout");

// ─── Banner ──────────────────────────────────────────────────────────────
console.log("┌─────────────────────────────────────────┐");
console.log("│  微信 ↔ DeepSeek V4 Flash 桥接           │");
console.log("│  weixin-claude-bridge v1.0.0             │");
console.log("└─────────────────────────────────────────┘\n");

// ─── 前置检查 ────────────────────────────────────────────────────────────

// 检查 Node 版本
const [major] = process.versions.node.split(".").map(Number);
if (major < 22) {
  console.error("❌ 需要 Node.js >= 22，当前版本:", process.versions.node);
  console.error("   请升级 Node.js 后重试。");
  process.exit(1);
}

// 检查 API Key
if (!API_KEY) {
  console.error("❌ 未配置 API_KEY");
  console.error("");
  console.error("   请在项目根目录创建 .env 文件，内容如下：");
  console.error("");
  console.error("   API_KEY=sk-xxxxxxxxxxxxxxxxxxxx");
  console.error("   MODEL=deepseek-v4-flash");
  console.error("   API_BASE_URL=https://api.deepseek.com");
  console.error("");
  process.exit(1);
}

// ─── 退出登录 ────────────────────────────────────────────────────────────
if (doLogout) {
  logout({ log: console.log });
  process.exit(0);
}

// ─── 预取二维码 URL（在任何终端都能看到）───────────────────────────────
async function fetchQRCodeUrl() {
  const url =
    "https://ilinkai.weixin.qq.com/ilink/bot/get_bot_qrcode?bot_type=3";
  try {
    const res = await fetch(url);
    if (!res.ok) {
      console.error(`⚠️  获取二维码失败: HTTP ${res.status}`);
      return null;
    }
    const data = await res.json();
    return data.qrcode_img_content || null;
  } catch (err) {
    console.error(`⚠️  获取二维码失败: ${err.message}`);
    return null;
  }
}

// ─── 主流程 ──────────────────────────────────────────────────────────────
async function main() {
  // ---- 1. 打印配置 ----
  console.log(`🔑 API Key: ${API_KEY.slice(0, 8)}...`);
  console.log(`🧠 模型: ${MODEL}\n`);

  // ---- 2. 处理登录 ----
  if (forceLogin || !isLoggedIn()) {
    // 预取二维码 URL，确保用户一定有可用的链接
    console.log("📱 正在获取登录二维码...\n");
    const qrUrl = await fetchQRCodeUrl();

    if (qrUrl) {
      console.log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
      console.log("🔗 二维码链接（用浏览器打开扫码）：");
      console.log(`   ${qrUrl}`);
      console.log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
      console.log("");
      console.log("💡 如果下方未显示二维码图案，请复制上面的链接");
      console.log("   在浏览器中打开，然后用微信扫描。\n");
    }

    // SDK 的 login 还会再打印一次 Unicode 二维码（如果终端支持的话）
    try {
      await login({
        log: (msg) => {
          // 过滤冗余日志
          if (!msg.includes("[weixin]")) console.log(msg);
        },
      });
    } catch (err) {
      console.error(`\n❌ 登录失败: ${err.message}`);
      process.exit(1);
    }
  } else {
    console.log("✅ 已登录（复用已有登录态）");
    console.log("   如需重新扫码，请运行: npm run login\n");
  }

  // ---- 3. 验证 API 连通性 ----
  console.log("\n🔍 正在验证 API 连通性...");
  const apiOk = await verifyApiKey();
  if (!apiOk) {
    console.error("\n❌ API 连通性测试失败，请检查配置。");
    process.exit(1);
  }
  console.log("✅ API 连通正常\n");

  // ---- 4. 创建 Agent 并启动 ----
  console.log("🚀 正在启动桥接...\n");

  const agent = createClaudeAgent({
    onError: (userId, err) => {
      console.error(`[ERROR] ${userId.slice(-12)}:`, err.message);
    },
  });

  const abortController = new AbortController();

  const shutdown = async (signal) => {
    console.log(`\n\n👋 收到 ${signal}，正在退出...`);
    abortController.abort();
    await new Promise((r) => setTimeout(r, 1000));
    process.exit(0);
  };

  process.on("SIGINT", () => shutdown("SIGINT"));
  process.on("SIGTERM", () => shutdown("SIGTERM"));

  try {
    const bot = start(agent, {
      abortSignal: abortController.signal,
      log: (msg) => {
        if (
          msg.includes("error") ||
          msg.includes("Error") ||
          msg.includes("fail") ||
          msg.includes("session expired")
        ) {
          console.error(`[sdk] ${msg}`);
        }
      },
    });

    console.log("✅ 桥接已启动！");
    console.log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
    console.log("📱 在微信中向你的 ClawBot 发消息即可");
    console.log("💡 支持指令: /help /clear /status /model");
    console.log("🛑 按 Ctrl+C 退出");
    console.log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n");

    await bot.wait();
  } catch (err) {
    if (err.message?.includes("aborted")) {
      // 正常退出
    } else {
      console.error(`\n❌ 桥接异常退出: ${err.message}`);
      process.exit(1);
    }
  }
}

main().catch((err) => {
  console.error("Fatal:", err.message);
  process.exit(1);
});
