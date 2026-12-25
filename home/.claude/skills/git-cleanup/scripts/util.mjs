import { spawn } from 'node:child_process';
import fs from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';

const redact = (value) =>
  String(value).replace(/(https?:\/\/)[^\s/@]+@/g, '$1[redacted]@');

export async function run(command, args = [], options = {}) {
  const { cwd, input, env = {}, allowFailure = false } = options;
  const childEnv = { ...process.env, ...env };
  if (command === 'git' || command === 'wt') {
    // wt --no-hooks covers Worktrunk hooks; this covers native Git hooks too.
    const count = Number(childEnv.GIT_CONFIG_COUNT ?? 0);
    if (!Number.isSafeInteger(count) || count < 0)
      throw new Error('Invalid GIT_CONFIG_COUNT.');
    childEnv[`GIT_CONFIG_KEY_${count}`] = 'core.hooksPath';
    childEnv[`GIT_CONFIG_VALUE_${count}`] = '/dev/null';
    childEnv.GIT_CONFIG_COUNT = String(count + 1);
  }
  const result = await new Promise((resolve, reject) => {
    const child = spawn(command, args, {
      cwd,
      env: childEnv,
      stdio: ['pipe', 'pipe', 'pipe'],
    });
    const stdout = [];
    const stderr = [];
    child.stdout.on('data', (data) => stdout.push(data));
    child.stderr.on('data', (data) => stderr.push(data));
    child.on('error', reject);
    child.on('close', (code) => {
      resolve({
        code: code ?? 1,
        stdout: Buffer.concat(stdout).toString('utf8'),
        stderr: Buffer.concat(stderr).toString('utf8'),
      });
    });
    child.stdin.on('error', (error) => {
      if (error.code !== 'EPIPE')
        reject(error instanceof Error ? error : new Error(String(error)));
    });
    child.stdin.end(input);
  });
  if (result.code !== 0 && !allowFailure) {
    const error = new Error(
      redact(
        `${command} exited ${result.code}: ${result.stderr.trim().slice(0, 1500)}`,
      ),
    );
    error.code = result.code;
    error.command = command;
    throw error;
  }
  return result;
}

export async function git(repo, args, options = {}) {
  return (await run('git', ['-C', repo, ...args], options)).stdout;
}

const worktrunkChecks = new Map();

/**
 * @description Whether Worktrunk (`wt`) runs here. Where it does not, as in a
 * cloud sandbox, worktrees are created and removed with Git's own commands.
 * `GIT_CLEANUP_WORKTRUNK=0` takes the Git path even where `wt` is installed.
 */
export function hasWorktrunk(command = 'wt') {
  if (process.env.GIT_CLEANUP_WORKTRUNK === '0') return Promise.resolve(false);
  let check = worktrunkChecks.get(command);
  if (!check) {
    check = run(command, ['--version'], { allowFailure: true }).then(
      (result) => result.code === 0,
      () => false,
    );
    worktrunkChecks.set(command, check);
  }
  return check;
}

/**
 * @description Where Git puts a new worktree for `branch` when Worktrunk does
 * not: beside the primary checkout, named as Worktrunk's default template names
 * it.
 */
export const siblingWorktreePath = (mainPath, branch) =>
  path.join(
    path.dirname(mainPath),
    `${path.basename(mainPath)}.${branch.replaceAll('/', '-')}`,
  );

/**
 * @description Extract the clove clone name from Git's worktree lock reason
 * (`clove clone: remove it with \`clove rm <name>\` ...`), or null for any
 * other lock.
 */
export function cloveCloneFromLockReason(reason) {
  if (!reason) return null;
  const match = reason.match(
    /^clove clone: remove it with `clove rm ([^`\s]+)`/,
  );
  return match ? match[1] : null;
}

const exists = (file) =>
  fs.lstat(file).then(
    () => true,
    (error) => {
      if (error.code === 'ENOENT') return false;
      throw error;
    },
  );

/**
 * @description What clove's own state says about a clone of the repository at
 * `mainPath`. It is read from disk because `clove ls` waits on clove's locks
 * for minutes on a busy machine, and leaves half-created clones out.
 *
 * - `unknown`: clove has no state for it.
 * - `ready`: `clove remove` can act on it.
 * - `queued`: `clove remove` ran, and clove removes it once nothing uses it.
 * - `creating`: a `clove new` is still at work on it.
 * - `half_created`: its `clove new` died before writing `meta.json`. The
 *   checkout works, but every clove command answers `no clone matches`, and
 *   `clove gc --apply` deletes all such clones without looking for work.
 */
export async function cloveCloneState(mainPath, clone) {
  const repos = path.join(
    process.env.CLOVE_HOME ?? path.join(os.homedir(), '.clove'),
    'repos',
  );
  const main = await fs.realpath(mainPath);
  for (const name of await fs.readdir(repos).catch(() => [])) {
    const root = await fs
      .readFile(path.join(repos, name, 'repo.json'), 'utf8')
      .then((text) => fs.realpath(JSON.parse(text).root))
      .catch(() => null);
    if (root !== main) continue;
    const directory = path.join(repos, name, 'clones', clone);
    if (!(await exists(directory))) continue;
    if (await exists(path.join(directory, 'remove-when-free.json')))
      return { status: 'queued', directory };
    if (await exists(path.join(directory, 'meta.json')))
      return { status: 'ready', directory };
    const lock = path.join(directory, 'creating.lock');
    // Only macOS images are removed here, so elsewhere a lock file counts as held.
    const held =
      (await exists(lock)) &&
      (process.platform !== 'darwin' ||
        (
          await run('lockf', ['-k', '-n', '-s', '-t', '0', lock, 'true'], {
            allowFailure: true,
          })
        ).code !== 0);
    return { status: held ? 'creating' : 'half_created', directory };
  }
  return { status: 'unknown', directory: null };
}

/**
 * @description Remove one half-created clone, as `clove gc --apply` would,
 * but only this one and only when it is clean and nothing has it open.
 */
async function removeHalfCreatedClone(repo, worktreePath, directory) {
  const dirt = await git(worktreePath, ['status', '--porcelain']);
  if (dirt.trim())
    throw new Error('The half-created clove clone has uncommitted changes.');
  // Without -force, hdiutil refuses while a process has the volume open.
  const mount = path.dirname(worktreePath);
  await run('hdiutil', ['detach', mount]);
  await git(repo, ['worktree', 'unlock', worktreePath]);
  await git(repo, ['worktree', 'remove', worktreePath]);
  await fs.rm(directory, { recursive: true });
  await fs.rmdir(mount).catch((error) => {
    if (error.code !== 'ENOENT') throw error;
  });
}

/**
 * @description Remove a clone for good: its work is already preserved, and
 * clove's trash would hold its disk for days. clove reads every clone while it
 * removes one, so it fails naming another clone that a session deletes
 * meanwhile; that failure is retried.
 */
async function removeCloveClone(repo, clone, attempts = 3) {
  try {
    await run(
      'clove',
      [
        'remove',
        '-C',
        repo,
        '--keep-branch',
        '--no-teardown',
        '--keep-forks',
        '--purge',
        clone,
      ],
      { cwd: repo },
    );
  } catch (error) {
    const missing = /no clone named `([^`]+)`/.exec(error.message)?.[1];
    if (attempts <= 1 || missing === undefined || missing === clone)
      throw error;
    await removeCloveClone(repo, clone, attempts - 1);
  }
}

export async function listWorktreeEntries(repo) {
  const raw = await git(repo, ['worktree', 'list', '--porcelain', '-z']);
  const entries = [];
  let current = null;
  for (const field of raw.split('\0')) {
    if (!field) {
      if (current) entries.push(current);
      current = null;
    } else if (field.startsWith('worktree ')) {
      current = {
        path: field.slice('worktree '.length),
        branch: null,
        locked: null,
        prunable: null,
      };
    } else if (current && field.startsWith('branch refs/heads/')) {
      current.branch = field.slice('branch refs/heads/'.length);
    } else if (current && field.startsWith('locked')) {
      current.locked = field.length > 6 ? field.slice(7) : '';
    } else if (current && field.startsWith('prunable')) {
      current.prunable = field.length > 8 ? field.slice(9) : '';
    }
  }
  if (current) entries.push(current);
  return entries;
}

/**
 * @description Remove the linked worktree of `branch`, keeping the branch; Git
 * finds it by branch, as Worktrunk does, unless `worktreePath` names it. Clove
 * clones carry a git worktree lock so plain git/wt cannot delete their disk
 * images and are removed via `clove remove --keep-branch --purge`, or
 * here when clove never finished creating them. All paths refuse a worktree
 * with uncommitted changes. Returns `queued` when clove removes the clone
 * later, once nothing uses it, and `removed` otherwise.
 */
export async function removeWorktree(repo, branch, worktreePath) {
  const entries = await listWorktreeEntries(repo);
  const entry =
    (worktreePath
      ? entries.find((item) => item.path === worktreePath)
      : null) ?? entries.find((item) => item.branch === branch);
  const cloveClone = cloveCloneFromLockReason(entry?.locked);
  if (cloveClone) {
    const mainPath = entries[0].path;
    const before = await cloveCloneState(mainPath, cloveClone);
    if (before.status === 'creating')
      throw new Error('clove is still creating this clone.');
    if (before.status === 'half_created') {
      await removeHalfCreatedClone(repo, entry.path, before.directory);
      return 'removed';
    }
    if (before.status !== 'queued')
      await removeCloveClone(repo, cloveClone);
    const after = await cloveCloneState(mainPath, cloveClone);
    return after.status === 'queued' ? 'queued' : 'removed';
  }
  if (await hasWorktrunk()) {
    await run('wt', [
      '-C',
      repo,
      'remove',
      '--foreground',
      '--no-hooks',
      '--no-delete-branch',
      branch,
    ]);
    return 'removed';
  }
  const target = worktreePath ?? entry?.path ?? null;
  if (target === null) throw new Error(`No worktree checks out ${branch}.`);
  await run('git', ['-C', repo, 'worktree', 'remove', target]);
  return 'removed';
}

/**
 * @description Create `branch` at `base` in a new worktree beside the primary
 * checkout at `mainPath`, without entering it or running hooks.
 */
export async function createWorktree(repo, mainPath, branch, base, options) {
  if (await hasWorktrunk())
    return await run(
      'wt',
      [
        '-C',
        repo,
        'switch',
        '--create',
        '--base',
        base,
        '--no-hooks',
        '--no-cd',
        '--format=json',
        branch,
      ],
      options,
    );
  return await run(
    'git',
    [
      '-C',
      repo,
      'worktree',
      'add',
      '-b',
      branch,
      siblingWorktreePath(mainPath, branch),
      base,
    ],
    options,
  );
}

// Harnesses that run a process per session, in that session's checkout.
const SESSION_COMMANDS = new Set(['amp', 'antigravity', 'claude', 'codex']);

const isAlive = (pid) => {
  try {
    process.kill(pid, 0);
    return true;
  } catch {
    return false;
  }
};

/**
 * @description The live agent sessions of this user, each with the folder its
 * process runs in. Fails when a live session's folder cannot be read: its
 * checkout would look unused.
 */
export async function liveSessions() {
  const sessions = [];
  if (process.platform === 'linux') {
    for (const name of await fs.readdir('/proc')) {
      if (!/^\d+$/.test(name)) continue;
      const command = await fs
        .readFile(`/proc/${name}/comm`, 'utf8')
        .then((text) => text.trim())
        .catch(() => null);
      if (!SESSION_COMMANDS.has(command)) continue;
      const folder = await fs.readlink(`/proc/${name}/cwd`).catch(() => null);
      sessions.push({ pid: Number(name), command, folder });
    }
  } else {
    const listed = await run('ps', [
      '-U',
      String(process.getuid()),
      '-o',
      'pid=,comm=',
    ]);
    for (const line of listed.stdout.split('\n')) {
      const match = line.match(/^\s*(\d+)\s+(.+?)\s*$/);
      const command = match && path.basename(match[2]);
      if (SESSION_COMMANDS.has(command))
        sessions.push({ pid: Number(match[1]), command, folder: null });
    }
    if (sessions.length) {
      // lsof exits 1 when any one of the processes has ended since.
      const open = await run(
        'lsof',
        ['-a', '-d', 'cwd', '-p', sessions.map((s) => s.pid).join(), '-Fn'],
        { allowFailure: true },
      );
      let session;
      for (const line of open.stdout.split('\n'))
        if (line.startsWith('p'))
          session = sessions.find((s) => s.pid === Number(line.slice(1)));
        else if (line.startsWith('n') && session)
          session.folder = line.slice(1);
    }
  }
  const unread = sessions.find((s) => !s.folder && isAlive(s.pid));
  if (unread)
    throw new Error(
      `Cannot read which folder the live ${unread.command} session ${unread.pid} runs in.`,
    );
  return sessions.filter((s) => s.folder);
}

/**
 * @description The session of `sessions` that runs in `checkout`, if any.
 * Worktrunk removes a checkout by moving it to
 * `<commonDir>/wt/trash/<folder>-<seconds>`. A session it was removed under
 * still runs there, and T3 Code recreates the checkout for it at the old path.
 */
export function sessionInCheckout(sessions, commonDir, checkout) {
  const trash = path.join(commonDir, 'wt', 'trash') + path.sep;
  const name = path.basename(checkout);
  return sessions.find(
    ({ folder }) =>
      folder === checkout ||
      folder.startsWith(checkout + path.sep) ||
      (folder.startsWith(trash) &&
        folder
          .slice(trash.length)
          .split(path.sep)[0]
          .match(/^(.*)-\d+$/)?.[1] === name),
  );
}

// A path staged one way and then changed again in the working tree has two
// versions. The code commit keeps the working one, and the mixed reset after
// it drops the staged one, so such a worktree stays for its developer.
export const partiallyStaged = (staged, changedAgain) => {
  const again = new Set(changedAgain);
  return staged.filter((file) => again.has(file));
};

export const shellQuote = (value) =>
  "'" + String(value).replaceAll("'", "'\\''") + "'";

export async function writeJson(file, data) {
  await fs.mkdir(path.dirname(file), { recursive: true });
  const temporary = `${file}.${process.pid}.tmp`;
  await fs.writeFile(temporary, `${JSON.stringify(data, null, 2)}\n`, {
    mode: 0o600,
  });
  await fs.rename(temporary, file);
}
