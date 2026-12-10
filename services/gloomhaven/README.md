## Included projects

- https://github.com/Lurkars/gloomhavensecretariat
- https://github.com/Lurkars/ghs-server

## Dependencies

- These services can run locally. Various Networks and dependencies can be removed if you only want local access.
- Public access via Reverse Proxy requires the `public` Service and Network


## Environment and Configuration

### Files
1. `services\gloomhaven\configtemplates\ghs\application.properties` should be copied to your configuration volume (`${DIR_CONFIG}`/ghs). The GHS Server mounts this file for additional configuration.
1. Consider modifying the Caddyfile for your prefered external sub-domain. Must match `EXTERNAL_GHS`

### Ports
- `PORT_GHS_CLIENT`
- `PORT_GHS_SERVER`

### URLs
- `EXTERNAL_GHS` - how the client is exposed via Reverse Proxy to the public. You must also update the Caddyfile to match.
- `SERVER_URL` - universal. your internal url
- `DOMAIN` - universal. your public facing domain name

### Data and Backups
- `DIR_CONFIG` - universal. where the containers store their configuration data (aka Volume)

### Local Only
- Remove/Comment the Caddy-net Network
- Remove/Comment references to `EXTERNAL_GHS`, `DOMAIN`

## Backups
- This can be done per user from the web interface
- Alternatively, all incremental backups are available via the `DIR_CONFIG`