import dataSource from './data-source.js';

await dataSource.initialize();
await dataSource.runMigrations({ transaction: 'all' });
await dataSource.destroy();
