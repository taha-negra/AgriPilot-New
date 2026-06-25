const { Client } = require('pg');
const fs = require('fs');
const path = require('path');

const client = new Client({
  host: process.env.DB_HOST || 'localhost',
  port: parseInt(process.env.DB_PORT || '5432', 10),
  user: process.env.DB_USERNAME || 'postgres',
  password: process.env.DB_PASSWORD || '01102003',
  database: process.env.DB_DATABASE || 'AgriSense',
});

async function main() {
  const sqlPath = path.join(__dirname, '../migrations/2026-05-25-recolte-stock-vente-refonte.sql');
  const sql = fs.readFileSync(sqlPath, 'utf8');

  await client.connect();
  console.log('Connected to PostgreSQL');

  await client.query(sql);
  console.log('Migration executed successfully');

  await client.end();
}

main().catch((err) => {
  console.error('Migration failed:', err.message);
  process.exit(1);
});
