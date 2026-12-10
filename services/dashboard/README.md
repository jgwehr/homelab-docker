## Included projects

- https://github.com/benphelps/homepage

## Dependencies

- Hard dependency on the **infra** service stack, which provides the Docker Socket Proxy

## Environment and Configuration

### Files
1. Copy all files in `./configtemplates/homepage` to your config directory for homepage `${DIR_CONFIG}/homepage`. Modify as required
1. Create a dummy file on each physical drive you want monitored for diskspace. `setup-disk-space-monitoring.sh` is available as a guide or functioning tool. Homepage does not traverse files to determine diskspace/ The goal is to avoid preduce attack surfaces by providing a specific file instead of wildcard access to a drive or directory (eg. `/`). That riskier approach may reveal ssh keys, etc to Homepage which is absolutely unnecessary.

### Ports

- `PORT_SOCKY_PROXY` - defined as part of **infra**
- `PORT_DASH_HTTP`


### URLs
- `SERVER_URL` - universal. your internal url

### Functionality
- You may need to alter the `SYS_DISK#` variables in `.env` and related "dummy file" mappings in the *docker-compose* depending on your harddrive situation.
- Edit the new `widgets.yaml`. Align the `disk:` section to your Volume mappings
- Edit the new `docker.yaml`. Paste the value of `PORT_SOCKY_PROXY` into `port:`
- Refer to Homepage's documentation to customize the app beyond each of the containers; such as theme, bookmarks, etc.


### Data and Backups
- `DIR_CONFIG` - universal. where the containers store their configuration data (aka Volume)

## Backups
- If needed, standard backup of DIR_CONFIG. The vast majority of content is provided at run time by each *docker-compose*