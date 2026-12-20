const SCALE = ["none", "minimal", "low", "medium", "high", "xhigh", "max"];

const STRONG_SIGNALS = [
  /architect|архитектур/i,
  /refactor|рефактор/i,
  /migrat|миграц/i,
  /race condition|deadlock|гонк|взаимн\w* блокировк/i,
  /memory leak|утечк/i,
  /debug|отлад|дебаж/i,
  /root cause|найди причин|первопричин/i,
  /plan|спланир|декомпоз|разбей на шаги/i,
  /security|безопасн/i,
  /performance|производительн|оптимиз/i,
  /design|спроектир/i,
  /investigat|исследуй|разбер/i,
  /multi[- ]?file|многофайл|нескольк\w* файл/i,
  /reproduc|воспроизвед/i,
  /regression|регресс/i,
];

const MODERATE_SIGNALS = [
  /implement|реализ/i,
  /fix|исправ|почини/i,
  /bug|ошибк|баг/i,
  /test|тест/i,
  /rewrite|перепиши/i,
  /add|добав/i,
  /update|обнов/i,
  /change|измени/i,
  /why|почему/i,
];

const MAX_EXPLICIT_RE =
  /(?:^|\s)(?:ultrathink|max effort|effort\s*[:=]\s*max|#max)(?:\s|$)/i;

const TRIVIAL_RE =
  /(?:переименуй|rename|отформатируй|format|опечат|typo|git status|git diff|покажи|выведи|прочитай|открой|список|статус|что такое|what is|how does|как работает|сколько будет|посчитай|вычисли|calculate|^ls\b|^pwd\b|^cat\b|^rg\b|^grep\b|^\s*[\d\s()+\-*/=.,?!]+\s*$)/i;

const CONTINUATION_RE =
  /^\s*(?:ок(?:ей)?|ok(?:ay)?|давай|делай|продолжай|go ahead|continue|do it|yes|да|погнали|поехали)(?:\s|$|[.,!?])/i;

function countMatches(text, patterns) {
  let count = 0;
  for (const pattern of patterns) {
    if (pattern.test(text)) count++;
  }
  return count;
}

export function classifyEffort(rawText, agent = "") {
  const text = String(rawText ?? "").trim();
  if (!text) return "high";

  if (MAX_EXPLICIT_RE.test(text)) return "max";

  const lower = text.toLowerCase();
  const strongCount = countMatches(lower, STRONG_SIGNALS);
  const moderateCount = countMatches(lower, MODERATE_SIGNALS);
  const bullets = text
    .split("\n")
    .filter((line) => /^\s*(?:[-*]|\d+[.)])\s+/.test(line)).length;

  let score = strongCount * 3 + Math.min(moderateCount, 2);
  if (text.length >= 400) score += 1;
  if (text.length >= 1000) score += 2;
  if (bullets >= 3) score += 1;
  if (bullets >= 6) score += 1;
  if (String(agent).toLowerCase() === "plan" && score >= 2) score += 1;

  if (score >= 9) return "max";

  const continuation = CONTINUATION_RE.test(text);
  if (
    !continuation &&
    text.length <= 220 &&
    score < 3 &&
    TRIVIAL_RE.test(text)
  ) {
    return "low";
  }

  if (score >= 3 || continuation || text.length >= 400) return "high";
  if (text.length <= 140) return "medium";
  return "high";
}

function normalizedModelID(model) {
  const id = model?.modelID ?? model?.id;
  return typeof id === "string" ? id.trim() : "";
}

export function buildCatalog(raw) {
  const list = Array.isArray(raw) ? raw : raw?.data;
  const catalog = new Map();
  if (!Array.isArray(list)) return catalog;

  for (const model of list) {
    const providerID = model?.providerID;
    const modelID = normalizedModelID(model);
    if (typeof providerID !== "string" || !providerID || !modelID) continue;
    const variants = Array.isArray(model.variants)
      ? model.variants.filter(
          (variant) => variant && typeof variant.id === "string",
        )
      : [];
    catalog.set(`${providerID.toLowerCase()}/${modelID.toLowerCase()}`, {
      providerID,
      modelID,
      variants,
    });
  }
  return catalog;
}

function levelIndex(value) {
  if (typeof value !== "string") return -1;
  return SCALE.indexOf(value.trim().toLowerCase());
}

function variantLevel(variant) {
  const byID = levelIndex(variant?.id);
  if (byID >= 0) return byID;

  const settings = variant?.settings;
  if (!settings || typeof settings !== "object") return -1;

  if (settings.reasoning?.enabled === false) return levelIndex("none");
  if (settings.enable_thinking === false) return levelIndex("none");
  if (settings.thinking?.type === "disabled") return levelIndex("none");

  const candidates = [
    settings.reasoning?.effort,
    settings.reasoningEffort,
    settings.reasoning_effort,
    settings.effort,
    settings.thinking?.effort,
    settings.thinkingLevel,
    settings.output_config?.effort,
  ];
  for (const candidate of candidates) {
    const index = levelIndex(candidate);
    if (index >= 0) return index;
  }
  return -1;
}

export function resolveVariant(desired, variants) {
  const target = levelIndex(desired);
  if (target < 0) return undefined;

  const known = variants
    .map((variant) => ({ variant, level: variantLevel(variant) }))
    .filter((entry) => entry.level >= 0);
  if (known.length === 0) return undefined;

  let best = known[0];
  let bestDistance = Math.abs(best.level - target);
  for (const entry of known.slice(1)) {
    const distance = Math.abs(entry.level - target);
    if (
      distance < bestDistance ||
      (distance === bestDistance && entry.level > best.level)
    ) {
      best = entry;
      bestDistance = distance;
    }
  }
  return best.variant;
}

function cloneJSON(value) {
  return value === undefined ? undefined : JSON.parse(JSON.stringify(value));
}

export function applyEffortToOptions(options, desired, entry) {
  if (!options || typeof options !== "object" || !entry) {
    return { applied: false };
  }
  const variant = resolveVariant(desired, entry.variants ?? []);
  if (!variant) return { applied: false };

  const settings =
    variant.settings &&
    typeof variant.settings === "object" &&
    Object.keys(variant.settings).length > 0
      ? variant.settings
      : undefined;
  const payload = settings ?? variant.body;
  if (!payload || typeof payload !== "object") {
    return { applied: false, variantId: variant.id };
  }

  Object.assign(options, cloneJSON(payload));
  return { applied: true, variantId: variant.id };
}

function contentToText(content) {
  if (typeof content === "string") return content;
  if (!Array.isArray(content)) return "";
  return content
    .map((part) => {
      if (typeof part === "string") return part;
      if (part && typeof part === "object" && typeof part.text === "string") {
        return part.text;
      }
      return "";
    })
    .join("\n");
}

export function extractLastUserText(messages) {
  if (!Array.isArray(messages)) return "";
  for (let i = messages.length - 1; i >= 0; i--) {
    const message = messages[i];
    const role = String(message?.role ?? "").toLowerCase();
    if (role !== "user" && role !== "human") continue;
    const text = contentToText(message?.content ?? message?.text ?? "");
    if (text.trim()) return text.trim();
  }
  return "";
}

export function isExplicitVariant(variant) {
  return (
    typeof variant === "string" &&
    variant.trim() !== "" &&
    variant.trim().toLowerCase() !== "default"
  );
}

const LIMIT_RE =
  /quota|insufficient (?:credits?|balance|funds)|usage limit|billing|credit balance|payment required|exceeded .*limit|limit .*exceeded|context (?:length|window|overflow)|maximum context|token limit|(?:monthly|daily|weekly|hourly) (?:rate )?limit|subscription limit|out of credits/i;

const TRANSIENT_RE =
  /ECONNRESET|ECONNREFUSED|ECONNABORTED|ETIMEDOUT|EPIPE|ENOTFOUND|EAI_AGAIN|EHOSTUNREACH|ENETUNREACH|socket (?:connection )?(?:was )?closed|connection (?:lost|reset|closed|aborted)|fetch failed|network error|timed out|timeout|temporarily unavailable|bad gateway|service unavailable|gateway timeout|overloaded|upstream error|provider capacity is exhausted|too many requests|rate[\s_-]*limit/i;

const TERMINAL_RE =
  /invalid request|invalid api key|unauthorized|forbidden|model .* not found|unsupported|aborted|cancelled|canceled|content policy|payload too large/i;

const MAX_RETRY_ATTEMPTS = 3;
const LONG_BACKOFF_ATTEMPT = 4;
const MAX_RETRY_BASE_MS = 30_000;

export function isLimitError(error) {
  const status = Number(error?.status);
  if (status === 402) return true;
  const type = String(error?.type ?? "").toLowerCase();
  const message = String(error?.message ?? "");
  if (
    /(?:^|[._-])(?:quota|billing|usage|budget|insufficient|credit)/.test(type)
  ) {
    return true;
  }
  return LIMIT_RE.test(`${type} ${message}`);
}

export function isTransientError(error) {
  if (isLimitError(error)) return false;
  const status = Number(error?.status);
  if ([408, 425, 429, 500, 502, 503, 504, 529].includes(status)) return true;

  const type = String(error?.type ?? "").toLowerCase();
  if (
    /(?:transport|network|timeout|overload|server.?error|unavailable|connection|rate.?limit|capacity)/.test(
      type,
    )
  ) {
    return true;
  }
  return TRANSIENT_RE.test(String(error?.message ?? ""));
}

export function isTerminalError(error) {
  const status = Number(error?.status);
  if ([400, 401, 403, 404, 405, 409, 413, 415, 422].includes(status)) {
    return true;
  }
  const type = String(error?.type ?? "").toLowerCase();
  if (
    /(?:invalid|auth|permission|not.?found|unsupported|content.?policy|abort|cancel|context.?overflow)/.test(
      type,
    )
  ) {
    return true;
  }
  return TERMINAL_RE.test(String(error?.message ?? ""));
}

export function retryDelay(attempt, random = Math.random) {
  const exponent = Math.max(0, Number(attempt) - 1);
  const base = Math.min(1500 * 2 ** exponent, MAX_RETRY_BASE_MS);
  const jitter = Math.floor(random() * 250);
  return base + jitter;
}

export function decideRetry(
  error,
  attempt,
  currentDecision,
  random = Math.random,
) {
  if (isLimitError(error) || isTerminalError(error)) {
    return { retry: false };
  }
  if (!isTransientError(error)) return undefined;
  const safeAttempt = Math.max(1, Number(attempt) || 1);
  if (currentDecision?.retry === true) {
    if (safeAttempt < LONG_BACKOFF_ATTEMPT) return currentDecision;
    return {
      ...currentDecision,
      delay: Math.max(
        Number(currentDecision.delay) || 0,
        retryDelay(safeAttempt, random),
      ),
    };
  }
  if (safeAttempt >= MAX_RETRY_ATTEMPTS) return { retry: false };
  return { retry: true, delay: retryDelay(safeAttempt, random) };
}

export const __test = {
  SCALE,
  MAX_RETRY_ATTEMPTS,
  variantLevel,
};
