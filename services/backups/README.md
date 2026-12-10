## Included projects

- [ghcr.io/databasus/databasus:latest](https://github.com/databasus/databasus)

## Dependencies


## Environment and Configuration

### Ports
- `PORT_DATABASUS`

### URLs
- `SERVER_URL` - universal. your internal url

### Container User Ids
OPTIONAL - You can choose to create a container-specific system user. See `/<repo>/scripts/environment-server/create-user-per-service.sh` for guidance.
- `PUID_DATABASUS`
- `PGID_DOCKER`

### Backing up a database
See Databasus documentation.

HIGHLY ENCOURAGED - the backup tools only needs read-only permission. Creating such a user in each target database is highly encouraged for security reasons. See `./scripts/setup-mariadb-readonly-user.sh` for guidance.

### Data and Backups
- `${DIR_DB}/databasus` # Databasus runs an embedded PostgreSQL instance inside the container to store user accounts, schedules, backup history, and encrypted credentials.
- `${DIR_BACKUPS}/databasus` # When using the default local storage destination, resulting backup archives are written to this subdirectory
- `${DIR_BACKUPS}/databasus:` # Redundant, but clearer option to set within databasus
- `${DIR_CACHE}/databasus` # Active dumps and WAL files are staged here during compression and encryption before moving to their final storage destination


## Backups
- Databasus backs itself up