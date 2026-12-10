## Included projects

- https://github.com/paperless-ngx/paperless-ngx
- https://github.com/valkey-io/valkey-container
- https://github.com/MariaDB/server

## Dependencies

- I run these services locally
- Samba can be configured to make "consuming" or ingesting documents more user-friendly


## Environment and Configuration

### Files


### Ports
- `PORT_PAPERLESS`

### URLs
- `SERVER_URL` - universal. your internal url
- `DOMAIN` - universal. your external url
- `EXTERNAL_PAPERLESS` - for reverse proxy

### Secrets
See Docker documentation or `/<repo-root>/scripts/create-docker-secret.sh` for help creating Docker Secrets
- Create a docker secret for Paperless: `PAPERLESS_SECRETKEY`
- Create docker secrets for MariaDB: `PAPERLESS_DB_PASSWORD` `PAPERLESS_DB_ROOT_PASSWORD`
- Once you've started Paperless, created an API user with minimal access to provide to Homepage: `HOMEPAGE_PAPERLESS_USERNAME` and `HOMEPAGE_PAPERLESS_PASSWORD`

### Databases
- Valkey is set up to be plug and play
- MariaDB database name: `PAPERLESS_DB_NAME`
- MariaDB database user: `PAPERLESS_DB_USER`
- MariaDB database password: `PAPERLESS_DB_PASSWORD`

### Single Sign-On
Standard OIDC
- My stack is dependent on VoidAuth via the /authentication/ service
- After creating a new OIDC App, copy and paste the Client ID and Secret to `PAPERLESS_OIDC_CLIENT_ID` and `PAPERLESS_OIDC_CLIENT_SECRET`
- The redirect URI for Paperless is `<your_domain>/api/auth/callback/oidc`
- `VOIDAUTH_NAME`

### Data and Backups
- `DIR_CONFIG` - universal. where the containers store their configuration data (aka Volume)
- `PAPERLESS_CONSUMEDIR` - this is where you'd configure SAMBA to allow network access to. Files placed in this directory are consumed, and moved, by paperless
- `DIR_BACKUPS` - Document export commands go here
- `DIR_STATIC` - uploaded documents go here
- `DIR_DB` - Redis and MariaDB store their data here
- `DIR_SECRETS` - Docker Secrets


## Backups
- Paperless has an verbose way of storing documents, with many duplicates. Read the documentation and decide what is best for you.
- Documents can be exported to your CONFIG dir using `docker exec paperless document_exporter /usr/src/paperless/export --zip`
- Backup `classification_model.pickle` if you desire, though it's not needed. This is the machine-learned way it categorizes documents.
- If you use the backup.sh script, you may need to adjust the backup script to match `PAPERLESS_DB_USER` or `PAPERLESS_DB_NAME`