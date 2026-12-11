#!/usr/bin/env node
// Commandes de srv-dev sur les bases des services, identiques sous Windows, macOS et Linux.
// Tout passe par docker compose, sans shell intermédiaire. Le déploiement lui-même n'a pas
// besoin de ce script : docker compose pull && docker compose up -d (voir package.json).
//
// Usage : node scripts/srv-dev.mjs <commande> [arguments]   (ou via npm run, voir package.json)

import { spawnSync } from 'node:child_process';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');

function docker(args, { allowFailure = false } = {}) {
  const res = spawnSync('docker', args, { cwd: ROOT, stdio: 'inherit', env: process.env });
  if (res.error) {
    console.error(`srv-dev: impossible de lancer docker : ${res.error.message}`);
    process.exit(1);
  }
  if (res.status !== 0 && !allowFailure) process.exit(res.status ?? 1);
  return res.status;
}

// Script d'init de Postgres (services/postgresql/init), lancé dans son conteneur.
function avenirsDatabases(...args) {
  docker(['compose', 'exec', '-T', 'postgresql-primary',
    '/docker-entrypoint-initdb.d/10-avenirs-databases.sh', ...args]);
}

const DB_SERVICES = ['api', 'back-office', 'interoperability', 'statistics', 'security'];

function dbService(name) {
  if (!DB_SERVICES.includes(name)) {
    console.error(`Service inconnu « ${name} » (attendu : ${DB_SERVICES.join(', ')})`);
    process.exit(1);
  }
  return name;
}

// Volume des fichiers de l'api : recréé vide, Docker y recopie les fichiers d'exemple de l'image.
function resetStorage() {
  docker(['compose', 'rm', '--stop', '--force', 'avenirs-portfolio-api']);
  docker(['volume', 'rm', 'srv-dev_file-storage'], { allowFailure: true });
  docker(['compose', 'up', '-d', 'avenirs-portfolio-api']);
}

const commands = {
  // npm run db:init               crée les rôles et bases absents (sans toucher aux autres)
  // npm run db:init -- api        idem pour un service
  // npm run db:clean -- api       supprime la base et les rôles d'un service
  // npm run db:reset -- api       base vide, puis redémarrage du service : Liquibase recrée
  //                               le schéma et les seeders le remplissent
  'db:init': (name) => (name ? avenirsDatabases('create', dbService(name)) : avenirsDatabases()),
  'db:clean': (name) => avenirsDatabases('drop', dbService(name)),
  'db:reset': (name) => {
    const service = dbService(name);
    avenirsDatabases('drop', service);
    avenirsDatabases('create', service);
    if (service === 'api') return resetStorage();
    docker(['compose', 'restart', `avenirs-portfolio-${service}`]);
  },
  'storage:reset': resetStorage,
  'pg:wal:checkpoint': () =>
    docker(['compose', 'exec', 'postgresql-primary', 'sh', '-c', 'psql -U "$POSTGRES_USER" -d postgres -c CHECKPOINT']),
  'pg:slots': () =>
    docker(['compose', 'exec', 'postgresql-primary', 'sh', '-c',
      'psql -U "$POSTGRES_USER" -d postgres -c "SELECT slot_name, active, wal_status FROM pg_replication_slots"']),
  'pg:restore': () =>
    docker(['compose', 'run', '--rm', '--no-deps', '--entrypoint', '', 'postgresql-primary', 'pg-restore.sh']),
};

const [name, ...args] = process.argv.slice(2);
if (!commands[name]) {
  console.error(`Commande inconnue « ${name ?? ''} ». Commandes : ${Object.keys(commands).join(', ')}`);
  process.exit(1);
}
commands[name](...args);
