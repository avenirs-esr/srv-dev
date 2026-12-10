#!/usr/bin/env node
// Lanceur de srv-dev, identique sous Windows (PowerShell, cmd, Git Bash), macOS et Linux.
//
// Les scripts bash du bootstrap ne tournent plus sur le poste mais dans le conteneur
// d'outils (tools/Dockerfile) : le poste n'a besoin que de Docker et de Node.
// Toutes les commandes passent par spawn avec des arguments séparés, sans shell
// intermédiaire, pour ne dépendre ni des guillemets ni de la version du shell.
//
// Usage : node scripts/srv-dev.mjs <commande> [arguments]   (ou via npm run, voir package.json)

import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { hostname } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const TOOLS_COMPOSE = ['compose', '-f', 'compose.tools.yaml'];

function run(cmd, args, { allowFailure = false, input } = {}) {
  const res = spawnSync(cmd, args, {
    cwd: ROOT,
    stdio: [input === undefined ? 'inherit' : 'pipe', 'inherit', 'inherit'],
    input,
    env: process.env,
  });
  if (res.error) {
    console.error(`srv-dev: impossible de lancer « ${cmd} » : ${res.error.message}`);
    if (res.error.code === 'ENOENT') console.error('Docker est-il installé et démarré ?');
    process.exit(1);
  }
  if (res.status !== 0 && !allowFailure) process.exit(res.status ?? 1);
  return res.status;
}

const docker = (args, opts) => run('docker', args, opts);

// Nom complet de la machine : les serveurs (dev, qualif, recette) sont reconnus par
// leur FQDN en *.recia.net. `hostname -f` n'existe pas sous Windows : repli sur le nom court.
function hostFqdn() {
  if (process.platform !== 'win32') {
    const res = spawnSync('hostname', ['-f'], { encoding: 'utf8' });
    const fqdn = (res.stdout || '').trim();
    if (res.status === 0 && fqdn) return fqdn;
  }
  return hostname();
}

// Variables transmises au conteneur d'outils.
function toolsEnv() {
  process.env.HOST_HOSTNAME = hostname();
  process.env.HOST_FQDN = hostFqdn();
  process.env.HOST_USER = process.env.USER || process.env.USERNAME || 'srv-dev';
  if (typeof process.getuid === 'function') {
    process.env.HOST_UID = String(process.getuid());
    process.env.HOST_GID = String(process.getgid());
  }
  // Docker rootless ou Podman : le socket n'est pas /var/run/docker.sock.
  const dockerHost = process.env.DOCKER_HOST || '';
  if (dockerHost.startsWith('unix://')) process.env.SRV_DEV_DOCKER_SOCKET = dockerHost.slice('unix://'.length);
}

// Fins de ligne : un poste Windows réglé avec core.autocrlf=true extrait les fichiers en
// CRLF, et bash dans le conteneur lit alors « dossier\r » au lieu de « dossier ».
// Changer de branche ne réécrit que les fichiers modifiés : un ancien clone garde ses CRLF
// même avec le .gitattributes. On remet donc en LF, avant chaque commande, tout fichier
// texte stocké en LF dans git mais extrait en CRLF (dépôt et sous-modules). Git ne voit
// aucune modification, puisque le contenu redevient celui du dépôt.
function git(dir, args) {
  const res = spawnSync('git', ['-C', dir, ...args], { encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 });
  return res.status === 0 ? res.stdout : null;
}

function fixLineEndings(dir = ROOT) {
  let fixed = 0;
  const eol = git(dir, ['ls-files', '-z', '--eol']);
  if (eol === null) return 0;
  for (const entry of eol.split('\0')) {
    const tab = entry.indexOf('\t');
    if (tab < 0) continue;
    const [index, worktree] = entry.slice(0, tab).trim().split(/\s+/);
    if (index !== 'i/lf' || (worktree !== 'w/crlf' && worktree !== 'w/mixed')) continue;
    const file = join(dir, entry.slice(tab + 1));
    writeFileSync(file, readFileSync(file, 'utf8').replace(/\r\n/g, '\n'));
    fixed++;
  }
  const stage = git(dir, ['ls-files', '-z', '--stage']) || '';
  for (const entry of stage.split('\0')) {
    if (!entry.startsWith('160000 ')) continue;
    const sub = join(dir, entry.slice(entry.indexOf('\t') + 1));
    if (existsSync(join(sub, '.git'))) fixed += fixLineEndings(sub);
  }
  return fixed;
}

let lineEndingsChecked = false;
function checkLineEndings() {
  if (lineEndingsChecked) return;
  lineEndingsChecked = true;
  const fixed = fixLineEndings();
  if (fixed > 0) {
    console.log(`srv-dev: ${fixed} fichier(s) remis en fins de ligne LF (extraits en CRLF par git).`);
    console.log('         Pour l\'éviter : git config --global core.autocrlf input');
  }
}

let toolsBuilt = false;
// Lance une commande bash dans le conteneur d'outils.
function tools(script, { allowFailure = false } = {}) {
  toolsEnv();
  checkLineEndings();
  if (!toolsBuilt) {
    docker([...TOOLS_COMPOSE, 'build', '--quiet', 'tools']);
    toolsBuilt = true;
  }
  return docker(
    [...TOOLS_COMPOSE, 'run', '--rm', '-e', 'JASYPT_ENCRYPTOR_PASSWORD', 'tools', 'bash', '-c', script],
    { allowFailure },
  );
}

// Le fichier .env racine existe seulement après un bootstrap : sans lui,
// docker compose ne peut pas lire docker-compose.yml.
const stackConfigured = () => existsSync(join(ROOT, '.env'));
const down = (extra = []) => {
  if (stackConfigured()) docker(['compose', 'down', ...extra], { allowFailure: true });
};

const CHECK = 'bash ./scripts/check-prerequisites.sh -vv';
const CLEAN = 'bash ./scripts/srv-dev-clean.sh -vv';
const BOOTSTRAP = 'bash ./scripts/srv-dev-bootstrap.sh -vv';

// Exécute un fichier SQL dans le conteneur Postgres (le psql du poste n'est plus requis).
function psqlFile(file) {
  const sql = readFileSync(join(ROOT, file));
  docker(
    ['compose', 'exec', '-T', 'postgresql-primary', 'sh', '-c',
      'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d template1'],
    { input: sql },
  );
}

const INIT_DIR = 'services/postgresql/avenirs-postgresql-overlay/init';
const DB_SERVICES = ['api', 'back-office', 'interoperability', 'statistics', 'security'];

// Crée la base d'un service si elle n'existe pas encore (sans toucher aux données existantes).
const DB_NAMES = { security: 'avenirs_access_control' };

function ensureDb(name) {
  const db = DB_NAMES[dbService(name)] ?? `avenirs_${name.replace(/-/g, '_')}`;
  const exists = docker(
    ['compose', 'exec', '-T', 'postgresql-primary', 'sh', '-c',
      `psql -U "$POSTGRES_USER" -d template1 -tAc "SELECT 1 FROM pg_database WHERE datname='${db}'" | grep -q 1`],
    { allowFailure: true },
  ) === 0;
  if (exists) return console.log(`srv-dev: base ${db} déjà présente`);
  console.log(`srv-dev: base ${db} absente, initialisation`);
  commands['db:init'](name);
}

function dbService(name) {
  if (!DB_SERVICES.includes(name)) {
    console.error(`Service inconnu « ${name} » (attendu : ${DB_SERVICES.join(', ')})`);
    process.exit(1);
  }
  return name;
}

// Secrets de .secrets.env (lignes « export CLE=valeur »), sans passer par un shell.
function readSecrets() {
  const file = join(ROOT, '.secrets.env');
  if (!existsSync(file)) {
    console.error('srv-dev: .secrets.env introuvable (Vaultwarden, ou .secrets.env.example)');
    process.exit(1);
  }
  const secrets = {};
  for (const line of readFileSync(file, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)=(.*)$/);
    if (m) secrets[m[1]] = m[2].trim().replace(/^(['"])(.*)\1$/, '$2');
  }
  return secrets;
}

// Lance un goal Liquibase de Maven dans le dépôt d'un service, connecté à la base de
// srv-dev (localhost:65432) avec le mot de passe de .secrets.env. Postgres exige un mot
// de passe pour toute connexion réseau : il est passé par MAVEN_OPTS, pas en argument,
// pour ne pas apparaître dans la liste des processus.
function liquibase(name, ...goals) {
  const service = dbService(name);
  const key = `SEC_AVENIRS_PORTFOLIO_${service.toUpperCase().replace(/-/g, '_')}_DB_PASSWORD`;
  const password = readSecrets()[key];
  if (!password) {
    console.error(`srv-dev: ${key} manque dans .secrets.env (voir .secrets.env.example)`);
    process.exit(1);
  }
  if (!goals.length) goals = ['update'];
  const res = spawnSync(process.platform === 'win32' ? 'mvn.cmd' : 'mvn', goals.map((g) => `liquibase:${g}`), {
    cwd: join(ROOT, 'services', 'avenirs-portfolio', `avenirs-portfolio-${service}`),
    stdio: 'inherit',
    shell: process.platform === 'win32',
    env: { ...process.env, MAVEN_OPTS: `${process.env.MAVEN_OPTS ?? ''} -Dliquibase.password=${password}`.trim() },
  });
  if (res.error) {
    console.error(`srv-dev: impossible de lancer Maven : ${res.error.message}`);
    process.exit(1);
  }
  if (res.status !== 0) process.exit(res.status ?? 1);
}

const commands = {
  // Déploiement complet : clean (en gardant les overlays), bootstrap, puis lancement.
  deploy: () => {
    tools(`${CHECK} && ${CLEAN} -keep-overlay && ${BOOTSTRAP}`);
    docker(['compose', 'up', '--build', '-d']);
  },
  'deploy:overwrite': () => {
    tools(`${CHECK} && ${CLEAN} && ${BOOTSTRAP} -overwrite`);
    docker(['compose', 'up', '--build', '-d']);
  },
  // Comme deploy mais au premier plan, avec les logs.
  'deploy-dev': () => {
    commands.clean();
    tools(BOOTSTRAP);
    docker(['compose', 'up', '--build']);
  },
  clean: () => {
    down();
    tools(CLEAN);
  },
  'clean:keep-overlay': () => {
    down();
    tools(`${CLEAN} -keep-overlay`);
  },
  purge: () => {
    down(['-v']);
    tools(`${CLEAN} --purge`);
    docker(['system', 'prune', '-a', '--volumes']);
  },
  reset: () => {
    commands.purge();
    tools(BOOTSTRAP);
    docker(['compose', 'up', '--build', '-d']);
  },
  'ls-containers': () =>
    docker(['ps', '--format', 'table {{.ID}}\t{{.Names}}\t{{.Status}}\t{{.Ports}}']),

  'pg:wal:checkpoint': () =>
    docker(['compose', 'exec', 'postgresql-primary', 'sh', '-c', 'psql -U "$POSTGRES_USER" -d postgres -c CHECKPOINT']),
  'pg:slots': () =>
    docker(['compose', 'exec', 'postgresql-primary', 'sh', '-c',
      'psql -U "$POSTGRES_USER" -d postgres -c "SELECT slot_name, active, wal_status FROM pg_replication_slots"']),
  'pg:restore': () =>
    docker(['compose', 'run', '--rm', '--no-deps', '--entrypoint', '', 'postgresql-primary', 'pg-restore.sh']),

  // npm run db:clean -- api   /   npm run db:init -- back-office
  'db:clean': (name) => psqlFile(`${INIT_DIR}/10_avenirs-${dbService(name)}_clean.generated.sql`),
  'db:init': (name) => psqlFile(`${INIT_DIR}/11_avenirs-${dbService(name)}_init-db.generated.sql`),
  'db:ensure': (name) => ensureDb(name),
  'db:ensure-all': () => DB_SERVICES.forEach(ensureDb),
  // npm run liquibase -- api update   /   npm run liquibase -- back-office diff
  liquibase: (name, ...goals) => liquibase(name, ...goals),
  'storage:reset': () => tools('bash services/avenirs-portfolio/scripts/reset-storage-volume.sh'),

  // Place chaque sous-module sur la branche de .gitmodules et la met à jour.
  // git exécute ce script avec son propre sh (fourni aussi par Git for Windows).
  'sync-modules': () =>
    run('git', ['submodule', 'foreach', '--recursive',
      'branch=$(git config -f "$toplevel/.gitmodules" "submodule.$name.branch" || echo master); ' +
      'echo "Switching $name to branch $branch"; ' +
      'git checkout "$branch" || git checkout -b "$branch" "origin/$branch"; git pull origin "$branch"']),

  // Lance une commande bash quelconque dans le conteneur d'outils :
  // npm run sh -- "bash scripts/migrate-storage-to-s3.sh"   (sans argument : shell interactif)
  sh: (...args) => {
    if (args.length) return tools(args.join(' '));
    toolsEnv();
    docker([...TOOLS_COMPOSE, 'build', '--quiet', 'tools']);
    return docker([...TOOLS_COMPOSE, 'run', '--rm', '-e', 'JASYPT_ENCRYPTOR_PASSWORD', 'tools', 'bash']);
  },
};

const [name, ...args] = process.argv.slice(2);
if (!commands[name]) {
  console.error(`Commande inconnue « ${name ?? ''} ». Commandes : ${Object.keys(commands).join(', ')}`);
  process.exit(1);
}
commands[name](...args);
