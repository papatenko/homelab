# oikb

Copies course files into Open WebUI knowledge bases on a schedule. It reads the source folder read-only and publishes no port.

1. Copy `oikb.example.yaml` to the host and fill in the knowledge base IDs.
2. Create the two key files on the host.
3. Set the variables from `example.env` in Portainer.

The folder structure, file filters and schedule are in the config file. Run only one copy, or two schedulers will sync the same knowledge bases.
