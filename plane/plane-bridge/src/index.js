/**
 * plane-bridge — Webhook bridge for Plane ↔ GitHub issue sync.
 *
 * Receives Plane webhooks on POST /webhooks/plane
 * Sync direction: Plane → GitHub Issues.
 */
const express = require('express');
const { Octokit } = require('octokit');
const MappingStore = require('./mapping-store');
const { mapIssueState, buildIssueBody } = require('./state-mapper');

// ── Config ──────────────────────────────────────────────────────────
const PORT = process.env.PORT || 3000;
const PLANE_BASE_URL = process.env.PLANE_BASE_URL || 'http://plane-api-1:8000';
const PLANE_EXTERNAL_URL = process.env.PLANE_EXTERNAL_URL || 'http://172.21.11.56:8080';
const BRIDGE_SHARED_SECRET = process.env.BRIDGE_SHARED_SECRET;
if (!BRIDGE_SHARED_SECRET) {
  console.error('FATAL: BRIDGE_SHARED_SECRET environment variable is required');
  process.exit(1);
}

const GITHUB_TOKEN = process.env.GITHUB_TOKEN;
if (!GITHUB_TOKEN) {
  console.error('FATAL: GITHUB_TOKEN environment variable is required');
  process.exit(1);
}

// Map Plane project IDs → GitHub repos
// Format: JSON array of { planeProjectId, githubRepo, planeProjectName }
const PROJECT_MAP = (() => {
  const raw = process.env.PROJECT_MAP;
  if (!raw) {
    console.error('FATAL: PROJECT_MAP environment variable is required');
    process.exit(1);
  }
  try {
    return JSON.parse(raw);
  } catch (e) {
    console.error('FATAL: Invalid PROJECT_MAP JSON:', e.message);
    process.exit(1);
  }
})();

function findProjectMap(projectId) {
  return PROJECT_MAP.find(p => p.planeProjectId === projectId) || null;
}

// ── Setup ───────────────────────────────────────────────────────────
const app = express();
app.use(express.json({ limit: '5mb' }));
app.use(express.urlencoded({ extended: true }));

const octokit = new Octokit({ auth: GITHUB_TOKEN });
const store = new MappingStore();

// ── Helpers ─────────────────────────────────────────────────────────

function requireBridgeSecret(req, res, next) {
  const provided =
    req.get('x-bridge-secret') ||
    req.get('x-webhook-secret') ||
    req.query.token;

  if (provided !== BRIDGE_SHARED_SECRET) {
    console.warn('  \u26d4 Rejected webhook/admin request: invalid bridge secret');
    return res.status(401).json({ error: 'unauthorized' });
  }

  return next();
}

/** Parse repo string "owner/repo" into { owner, repo } */
function parseRepo(repoFull) {
  const [owner, repo] = repoFull.split('/');
  return { owner, repo };
}

async function ensureLabels(owner, repo, labels) {
  for (const label of labels) {
    try {
      await octokit.rest.issues.getLabel({ owner, repo, name: label });
    } catch (err) {
      if (err.status !== 404) throw err;

      console.log(`  \u2192 Creating missing GitHub label "${label}" in ${owner}/${repo}`);
      await octokit.rest.issues.createLabel({
        owner,
        repo,
        name: label,
        color: '6b7280',
      });
    }
  }
}

/** Create or update a GitHub issue from a Plane issue payload */
async function syncToGithub(planeIssue, projectMap) {
  const { owner, repo } = parseRepo(projectMap.githubRepo);
  const mapping = store.get(planeIssue.project_id, planeIssue.id);

  const { state, state_reason, labels } = mapIssueState(planeIssue);
  const body = buildIssueBody(planeIssue, PLANE_EXTERNAL_URL, projectMap.planeProjectName);
  await ensureLabels(owner, repo, labels);

  if (mapping) {
    // Update existing GitHub issue
    console.log(`  \u2192 Updating GitHub issue #${mapping.github_issue_number} in ${projectMap.githubRepo}`);
    const updateParams = {
      owner,
      repo,
      issue_number: mapping.github_issue_number,
      title: planeIssue.name,
      body,
      state,
    };

    if (state_reason) updateParams.state_reason = state_reason;

    await octokit.rest.issues.update(updateParams);

    // Sync labels
    await octokit.rest.issues.setLabels({
      owner,
      repo,
      issue_number: mapping.github_issue_number,
      labels,
    });

    return { githubRepo: projectMap.githubRepo, githubIssueNumber: mapping.github_issue_number, action: 'updated' };
  } else {
    // Create new GitHub issue
    console.log(`  \u2192 Creating new GitHub issue in ${projectMap.githubRepo}`);
    const created = await octokit.rest.issues.create({
      owner,
      repo,
      title: `${planeIssue.name}`,
      body,
      labels,
    });

    store.set(planeIssue.project_id, planeIssue.id, projectMap.githubRepo, created.data.number);
    console.log(`  \u2705 Created: #${created.data.number}`);
    return { githubRepo: projectMap.githubRepo, githubIssueNumber: created.data.number, action: 'created' };
  }
}

// ── Webhook: Plane → GitHub ────────────────────────────────────────

app.post('/webhooks/plane', requireBridgeSecret, async (req, res) => {
  console.log('\U0001f4e5 Webhook recibido de Plane');

  try {
    const body = req.body;
    const eventName = body.event || body.webhook_event;
    const action = body.action || eventName;

    console.log(`  Event: ${eventName}, Action: ${action}`);

    // ── Resolve issue & project from Plane v1.3.1 webhook format ──
    // Plane sends: { event, action, data: { id, name, project: "uuid", ...issue fields } }
    let issue;
    let projectId;

    if (body.data && body.data.id && body.data.name) {
      // Plane v1.x: data IS the issue object
      issue = body.data;
      projectId = body.data.project;
      issue.project_id = projectId; // normalize for syncToGithub
      console.log(`  \u2139\ufe0f Issue: "${issue.name}" (${issue.id}) en project ${projectId}`);
    } else if (body.payload && body.payload.issue) {
      issue = body.payload.issue;
      projectId = issue.project || issue.project_id;
    } else if (body.payload && body.payload.id && body.payload.name) {
      issue = body.payload;
      projectId = issue.project || issue.project_id;
    } else {
      console.log('  \u26a0\ufe0f Unknown payload format, keys:', Object.keys(body).join(','));
      return res.status(200).json({ status: 'skipped', reason: 'unknown format' });
    }

    if (!projectId) {
      console.log('  \u26a0\ufe0f No project ID in payload');
      return res.status(200).json({ status: 'skipped', reason: 'no project' });
    }

    const projectMap = findProjectMap(projectId);
    if (!projectMap) {
      console.log(`  \u26a0\ufe0f No mapping for project ${projectId}`);
      return res.status(200).json({ status: 'skipped', reason: 'no mapping' });
    }

    // Handle issue deletion
    if (action && (action.includes('deleted') || action.includes('removed'))) {
      console.log('  \U0001f5d1\ufe0f Issue deleted, cleaning up mapping');
      store.remove(projectId, issue.id);
      return res.status(200).json({ status: 'removed' });
    }

    // Sync to GitHub
    const result = await syncToGithub(issue, projectMap);
    console.log(`  \u2705 ${result.action} GitHub #${result.githubIssueNumber}`);

    res.status(200).json({ status: 'ok', result });
  } catch (err) {
    console.error('  \u274c Error processing webhook:', err.message);
    if (err.status) console.error('  GitHub status:', err.status);
    res.status(500).json({ status: 'error', message: err.message });
  }
});

// ── Health & Admin ─────────────────────────────────────────────────

app.get('/health', (req, res) => {
  res.json({
    status: 'ok',
    uptime: process.uptime(),
    mappingsCount: store.getAll().length,
    projectMaps: PROJECT_MAP.map(p => ({
      projectId: p.planeProjectId,
      projectName: p.planeProjectName,
      repo: p.githubRepo,
    })),
  });
});

app.get('/mappings', (req, res) => {
  res.json(store.getAll());
});

app.post('/backfill/status', requireBridgeSecret, (req, res) => {
  const { planeProjectId, planeIssueId, githubRepo, githubIssueNumber } = req.body;
  if (!planeProjectId || !planeIssueId || !githubRepo || !githubIssueNumber) {
    return res.status(400).json({ error: 'Missing fields' });
  }
  store.set(planeProjectId, planeIssueId, githubRepo, githubIssueNumber);
  res.json({ status: 'ok' });
});

// ── Start ──────────────────────────────────────────────────────────

app.listen(PORT, '0.0.0.0', () => {
  console.log(`\U0001f680 plane-bridge listening on port ${PORT}`);
  console.log(`\U0001f4cb ${PROJECT_MAP.length} project mappings configured`);
  PROJECT_MAP.forEach(p => console.log(`  ${p.planeProjectName} \u2192 ${p.githubRepo}`));
  console.log(`\U0001f310 Plane external URL: ${PLANE_EXTERNAL_URL}`);
});
