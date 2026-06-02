/**
 * 本地工具 — 让 DeepSeek 能在你的电脑上干活
 *
 * 微信发消息 → DeepSeek 决定调用哪个工具 → 本地执行 → 结果回传 → DeepSeek 总结 → 回复微信
 */

import { execSync } from "node:child_process";
import { readFileSync, writeFileSync, existsSync } from "node:fs";
import { readdirSync } from "node:fs";
import os from "node:os";

// ─── 工具定义（OpenAI function calling 格式）────────────────────────────

export const TOOLS = [
  {
    type: "function",
    function: {
      name: "run_command",
      description:
        "在电脑上执行一条 Shell 命令并返回输出。用于运行程序、测试、查看系统状态、git 操作等。",
      parameters: {
        type: "object",
        properties: {
          command: {
            type: "string",
            description: "要执行的命令，如 'ls -la' 或 'npm test'",
          },
          workdir: {
            type: "string",
            description: "工作目录，默认为当前项目目录",
          },
        },
        required: ["command"],
      },
    },
  },
  {
    type: "function",
    function: {
      name: "read_file",
      description: "读取本地文件内容",
      parameters: {
        type: "object",
        properties: {
          path: { type: "string", description: "文件的绝对路径" },
          limit: {
            type: "integer",
            description: "最多返回多少行，默认 100 行",
          },
        },
        required: ["path"],
      },
    },
  },
  {
    type: "function",
    function: {
      name: "write_file",
      description: "将内容写入本地文件（覆盖或新建）",
      parameters: {
        type: "object",
        properties: {
          path: { type: "string", description: "文件的绝对路径" },
          content: { type: "string", description: "要写入的内容" },
        },
        required: ["path", "content"],
      },
    },
  },
  {
    type: "function",
    function: {
      name: "list_directory",
      description: "列出目录中的文件和子目录",
      parameters: {
        type: "object",
        properties: {
          path: { type: "string", description: "目录路径，默认当前目录" },
        },
      },
    },
  },
  {
    type: "function",
    function: {
      name: "system_info",
      description: "获取当前电脑的系统信息（操作系统、内存、磁盘空间、主机名等）",
      parameters: { type: "object", properties: {} },
    },
  },
];

// ─── 工具执行器 ─────────────────────────────────────────────────────────

const CMD_TIMEOUT_MS = 30_000; // 命令最长执行 30 秒
const CMD_MAX_OUTPUT = 10_000; // 输出最多截 10000 字符

/**
 * 执行单个工具调用，返回结果字符串。
 * @param {string} name - 工具名
 * @param {object} args - 参数
 * @returns {string}
 */
export function executeTool(name, args) {
  switch (name) {
    case "run_command":
      return execCommand(args.command, args.workdir);
    case "read_file":
      return readFile(args.path, args.limit);
    case "write_file":
      return writeFile(args.path, args.content);
    case "list_directory":
      return listDir(args.path);
    case "system_info":
      return getSystemInfo();
    default:
      return `未知工具: ${name}`;
  }
}

// ─── 各工具实现 ─────────────────────────────────────────────────────────

function execCommand(command, workdir) {
  try {
    const options = {
      timeout: CMD_TIMEOUT_MS,
      encoding: "utf-8",
      maxBuffer: CMD_MAX_OUTPUT,
      cwd: workdir || process.cwd(),
      shell: process.platform === "win32" ? "cmd.exe" : "/bin/bash",
    };
    const stdout = execSync(command, options);
    const output = stdout.slice(0, CMD_MAX_OUTPUT);
    if (!output.trim()) return "(命令执行成功，无输出)";
    return output;
  } catch (err) {
    const stdout = err.stdout?.slice(0, 2000) || "";
    const stderr = err.stderr?.slice(0, 2000) || "";
    return [
      `命令执行失败 (exit code: ${err.status ?? "unknown"})`,
      stdout ? `[stdout]\n${stdout}` : "",
      stderr ? `[stderr]\n${stderr}` : "",
    ]
      .filter(Boolean)
      .join("\n");
  }
}

function readFile(filePath, limit) {
  try {
    if (!existsSync(filePath)) return `文件不存在: ${filePath}`;
    const content = readFileSync(filePath, "utf-8");
    const lines = content.split("\n");
    const maxLines = limit || 100;
    if (lines.length <= maxLines) return content;
    return (
      lines.slice(0, maxLines).join("\n") +
      `\n\n... (共 ${lines.length} 行，仅显示前 ${maxLines} 行)`
    );
  } catch (err) {
    return `读取文件失败: ${err.message}`;
  }
}

function writeFile(filePath, content) {
  try {
    writeFileSync(filePath, content, "utf-8");
    return `✅ 已写入 ${Buffer.byteLength(content, "utf-8")} 字节到 ${filePath}`;
  } catch (err) {
    return `写入文件失败: ${err.message}`;
  }
}

function listDir(dirPath) {
  try {
    const target = dirPath || process.cwd();
    if (!existsSync(target)) return `目录不存在: ${target}`;
    const entries = readdirSync(target, { withFileTypes: true });
    const lines = entries.map((e) => {
      const type = e.isDirectory() ? "[DIR]" : e.isFile() ? "[FILE]" : "[LINK]";
      return `${type}  ${e.name}`;
    });
    return lines.length > 0 ? lines.join("\n") : `(空目录: ${target})`;
  } catch (err) {
    return `列出目录失败: ${err.message}`;
  }
}

function getSystemInfo() {
  try {
    const totalMem = (os.totalmem() / 1e9).toFixed(1);
    const freeMem = (os.freemem() / 1e9).toFixed(1);
    const uptime = formatUptime(os.uptime());
    return [
      `主机名: ${os.hostname()}`,
      `操作系统: ${os.type()} ${os.release()} (${os.arch()})`,
      `CPU: ${os.cpus().length} 核`,
      `内存: ${freeMem} GB 可用 / ${totalMem} GB 总计`,
      `运行时间: ${uptime}`,
      `用户目录: ${os.homedir()}`,
      `当前目录: ${process.cwd()}`,
      `Node.js: ${process.version}`,
    ].join("\n");
  } catch (err) {
    return `获取系统信息失败: ${err.message}`;
  }
}

function formatUptime(seconds) {
  const d = Math.floor(seconds / 86400);
  const h = Math.floor((seconds % 86400) / 3600);
  const m = Math.floor((seconds % 3600) / 60);
  const parts = [];
  if (d) parts.push(`${d}天`);
  if (h) parts.push(`${h}小时`);
  parts.push(`${m}分钟`);
  return parts.join("");
}
