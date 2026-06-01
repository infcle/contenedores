/**
 * MappingStore — Stores Plane ↔ GitHub issue ID mappings using JSON file.
 * Simple persistent storage for small-to-medium mapping datasets.
 */
const fs = require('fs');
const path = require('path');

const DB_PATH = process.env.MAPPING_DB_PATH || '/data/mappings.json';

class MappingStore {
  constructor(dbPath = DB_PATH) {
    this.dbPath = dbPath;
    this.data = this._load();
  }

  _load() {
    try {
      const dir = path.dirname(this.dbPath);
      if (!fs.existsSync(dir)) {
        fs.mkdirSync(dir, { recursive: true });
      }
      if (fs.existsSync(this.dbPath)) {
        const raw = fs.readFileSync(this.dbPath, 'utf8');
        return JSON.parse(raw);
      }
    } catch (err) {
      console.warn(`⚠️ Could not load mappings DB, starting fresh: ${err.message}`);
    }
    return { mappings: [] };
  }

  _save() {
    const dir = path.dirname(this.dbPath);
    if (!fs.existsSync(dir)) {
      fs.mkdirSync(dir, { recursive: true });
    }
    fs.writeFileSync(this.dbPath, JSON.stringify(this.data, null, 2));
  }

  _index(planeProjectId, planeIssueId) {
    return this.data.mappings.findIndex(
      m => m.planeProjectId === planeProjectId && m.planeIssueId === planeIssueId
    );
  }

  /** Store a new mapping */
  set(planeProjectId, planeIssueId, githubRepo, githubIssueNumber) {
    const idx = this._index(planeProjectId, planeIssueId);
    const entry = {
      planeProjectId,
      planeIssueId,
      githubRepo,
      githubIssueNumber,
      updatedAt: new Date().toISOString(),
    };

    if (idx >= 0) {
      this.data.mappings[idx] = { ...this.data.mappings[idx], ...entry };
    } else {
      entry.createdAt = new Date().toISOString();
      this.data.mappings.push(entry);
    }
    this._save();
  }

  /** Get GitHub issue info for a Plane issue */
  get(planeProjectId, planeIssueId) {
    const entry = this.data.mappings.find(
      m => m.planeProjectId === planeProjectId && m.planeIssueId === planeIssueId
    );
    return entry ? { github_repo: entry.githubRepo, github_issue_number: entry.githubIssueNumber } : null;
  }

  /** Get all mappings for a project */
  getByProject(planeProjectId) {
    return this.data.mappings.filter(m => m.planeProjectId === planeProjectId);
  }

  /** Get all mappings */
  getAll() {
    return this.data.mappings;
  }

  /** Check if a Plane issue is mapped */
  has(planeProjectId, planeIssueId) {
    return this._index(planeProjectId, planeIssueId) >= 0;
  }

  /** Remove a mapping */
  remove(planeProjectId, planeIssueId) {
    const idx = this._index(planeProjectId, planeIssueId);
    if (idx >= 0) {
      this.data.mappings.splice(idx, 1);
      this._save();
    }
  }
}

module.exports = MappingStore;
