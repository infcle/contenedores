/**
 * StateMapper — Converts Plane issue states to GitHub actions.
 *
 * Plane state groups: backlog, unstarted, started, completed, cancelled
 * GitHub actions: open issue, close issue, add/remove labels
 */
const STATE_LABEL_MAP = {
  backlog: 'status: backlog',
  unstarted: 'status: todo',
  started: 'status: in progress',
  completed: 'status: done',
  cancelled: 'status: cancelled',
};

const PRIORITY_LABEL_MAP = {
  urgent: 'priority: urgent',
  high: 'priority: high',
  medium: 'priority: medium',
  low: 'priority: low',
  none: null,
};

/**
 * Given a Plane issue, compute what GitHub actions to take.
 * Returns { state, labels, state_reason }
 */
function mapIssueState(planeIssue) {
  const stateGroup = planeIssue.state__group || 'unstarted';
  const labels = [];

  // Add state label
  const stateLabel = STATE_LABEL_MAP[stateGroup];
  if (stateLabel) labels.push(stateLabel);

  // Add priority label
  const priorityLabel = PRIORITY_LABEL_MAP[planeIssue.priority || 'none'];
  if (priorityLabel) labels.push(priorityLabel);

  // Closed states → close the GitHub issue
  if (stateGroup === 'completed' || stateGroup === 'cancelled') {
    return {
      state: 'closed',
      state_reason: stateGroup === 'completed' ? 'completed' : 'not_planned',
      labels,
    };
  }

  // Open states → ensure issue is open
  return {
    state: 'open',
    state_reason: null,
    labels,
  };
}

/**
 * Build a GitHub issue body from a Plane issue.
 * Includes a backlink to the Plane issue.
 */
function buildIssueBody(planeIssue, planeBaseUrl, planeProjectName) {
  const workspaceSlug = planeIssue.workspace__slug || planeIssue.workspace_slug || 'fel-bolivia';
  const projectId = planeIssue.project_id || planeIssue.project;
  const planeUrl = `${planeBaseUrl}/workspaces/${workspaceSlug}/projects/${projectId}/issues/${planeIssue.id}`;
  const description = planeIssue.description_html
    ? stripHtml(planeIssue.description_html).substring(0, 3000)
    : '*No description*';

  return [
    `> Sincronizado desde **Plane** — [Ver en Plane](${planeUrl})`,
    `> Proyecto: **${planeProjectName}** | Secuencia: #${planeIssue.sequence_id}`,
    '',
    '---',
    '',
    description || '*No description*',
    '',
    '---',
    '',
    `_🔄 Sincronizado automáticamente desde Plane_`,
  ].join('\n');
}

function stripHtml(html) {
  if (!html) return '';
  return html
    .replace(/<[^>]*>/g, '')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}

module.exports = { mapIssueState, buildIssueBody };
