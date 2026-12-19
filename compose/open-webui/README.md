# Open WebUI

Open WebUI is a self-hosted web interface for interacting with LLMs (large language models). It provides a user-friendly chat interface compatible with Ollama and other LLM backends.

## Services

| Service | Image                           | Port          |
| :------ | :------------------------------ | :------------ |
| `app`   | `ghcr.io/open-webui/open-webui` | `9000` → 8080 |

## Configuration

- The environment variable file (`.env`) should be configured; make sure to complete it before running.
  - `OLLAMA_BASE_URL` should point to your Ollama instance (e.g., `http://ollama:11434` if running in the same network).
  - `OPENWEBUI_API_KEY` is used for API authentication; set a strong, secure value.
  - See [Open WebUI's documentation](https://docs.openwebui.com/) for more information on supported environment variables and expected values.

## Data and backups

- All data, including conversations, settings, and downloaded models, is kept in the `data` volume.
- `backup-homelab` archives the `data` volume, copying its SQLite database consistently. The `cache/` directory inside it (embedding and speech-to-text models) can be excluded with `EXCLUDE_WITHIN`, since it's re-downloaded on demand. See [`scripts/`](../../scripts/README.md).
