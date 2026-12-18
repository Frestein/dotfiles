import { Plugin } from "@opencode/plugin";
import {
  applyEffortToOptions,
  buildCatalog,
  classifyEffort,
  decideRetry,
  extractLastUserText,
  isExplicitVariant,
} from "./decisions.js";

const EXCLUDED_AGENTS = new Set(["title", "summary", "compaction"]);
const MAX_TRACKED_SESSIONS = 500;
const CATALOG_TTL_MS = 5 * 60 * 1000;
const MISSING_CATALOG_REFRESH_MS = 30_000;
const DEBUG = process.env.OPENCODE_SMART_EFFORT_DEBUG === "1";

function debug(...args) {
  if (DEBUG) console.error("[smart-effort]", ...args);
}

function catalogKey(providerID, modelID) {
  return `${String(providerID).toLowerCase()}/${String(modelID).toLowerCase()}`;
}

function promptHash(text) {
  let hash = 2166136261;
  for (let i = 0; i < text.length; i++) {
    hash ^= text.charCodeAt(i);
    hash = Math.imul(hash, 16777619);
  }
  return (hash >>> 0).toString(36);
}

function remember(map, key, value) {
  if (map.size >= MAX_TRACKED_SESSIONS && !map.has(key)) {
    const oldest = map.keys().next();
    if (!oldest.done) map.delete(oldest.value);
  }
  map.set(key, value);
}

async function sessionHasExplicitVariant(ctx, sessionID) {
  try {
    const session = await ctx.session.get({ sessionID });
    return isExplicitVariant(session?.model?.variant);
  } catch {
    return false;
  }
}

export default Plugin.define({
  id: "smart-effort",
  async setup(ctx) {
    let catalog = new Map();
    let lastCatalogRefresh = 0;
    let lastMissingRefresh = 0;
    let refreshPromise = null;
    const stashed = new Map();

    const refreshCatalog = async () => {
      if (refreshPromise) return refreshPromise;
      refreshPromise = (async () => {
        try {
          catalog = buildCatalog(await ctx.model.list());
          lastCatalogRefresh = Date.now();
        } catch (error) {
          lastCatalogRefresh = Date.now();
          debug(
            "catalog refresh failed",
            error instanceof Error ? error.name : "Error",
          );
        } finally {
          refreshPromise = null;
        }
      })();
      return refreshPromise;
    };

    await refreshCatalog();

    await ctx.session.hook("prompt", async (event) => {
      try {
        const text = String(event.prompt?.text ?? "").trim();
        if (!text) return;
        if (await sessionHasExplicitVariant(ctx, event.sessionID)) {
          stashed.delete(event.sessionID);
          return;
        }

        const hash = promptHash(`${event.sessionID}:${text.slice(-4000)}`);
        if (stashed.get(event.sessionID)?.hash === hash) return;

        const effort = classifyEffort(text);
        remember(stashed, event.sessionID, { hash, effort });
        debug(`prompt session=${event.sessionID} effort=${effort}`);
      } catch (error) {
        debug("prompt skipped", error instanceof Error ? error.name : "Error");
      }
    });

    await ctx.session.hook("context", async (event) => {
      try {
        const agent = String(event.agent ?? "").toLowerCase();
        if (EXCLUDED_AGENTS.has(agent)) return;
        if (isExplicitVariant(event.model?.variant)) return;

        if (Date.now() - lastCatalogRefresh > CATALOG_TTL_MS) {
          await refreshCatalog();
        }

        const key = catalogKey(event.model.providerID, event.model.id);
        let entry = catalog.get(key);
        if (
          !entry &&
          Date.now() - lastMissingRefresh > MISSING_CATALOG_REFRESH_MS
        ) {
          lastMissingRefresh = Date.now();
          await refreshCatalog();
          entry = catalog.get(key);
        }
        if (!entry) {
          debug(`missing model=${key}`);
          return;
        }

        let decision = stashed.get(event.sessionID);
        if (!decision) {
          const text = extractLastUserText(event.messages);
          if (!text) return;
          decision = {
            hash: promptHash(`${event.sessionID}:${text.slice(-4000)}`),
            effort: classifyEffort(text, event.agent),
          };
          remember(stashed, event.sessionID, decision);
        }

        const result = applyEffortToOptions(
          event.options,
          decision.effort,
          entry,
        );
        debug(
          `apply session=${event.sessionID} agent=${event.agent} model=${key} effort=${decision.effort} variant=${result.variantId ?? "none"} applied=${result.applied}`,
        );
      } catch (error) {
        debug("context skipped", error instanceof Error ? error.name : "Error");
      }
    });

    await ctx.session.hook("retry", (event) => {
      try {
        const next = decideRetry(event.error, event.attempt, event.decision);
        if (next) event.decision = next;
        debug(
          `retry type=${event.error?.type ?? "unknown"} status=${event.error?.status ?? "none"} attempt=${event.attempt ?? "none"} decision=${JSON.stringify(event.decision)}`,
        );
      } catch (error) {
        debug("retry skipped", error instanceof Error ? error.name : "Error");
      }
    });
  },
});
