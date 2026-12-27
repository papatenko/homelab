# Parakeet-TDT 0.6B v3 on CPU

Private, CPU-only speech-to-text using NVIDIA's Parakeet-TDT 0.6B v3 through NeMo-Speech.cpp.

## Scope

- It is the only speech-to-text service in this repo. There is no fallback, so clients should show an error when it is down.
- It accepts plain WAV only. Clients must convert other formats first, for example with `ffmpeg -i input -ac 1 -ar 16000 output.wav`.
- The API is loopback-only by default and uses the existing OpenAI-compatible multipart route: `POST /v1/audio/transcriptions` with `model` and `file`, returning JSON with `text`.
- It runs one bounded HTTP worker, capped at 2 CPUs, 2 GiB RAM, and 256 PIDs.
- Persistent runtime binaries and the Q8 model cache are at `${DATA_DIR}`, outside the Portainer Git checkout. Set it to the approved durable NAS path in Portainer. Stage the validated release archive and model into that persistent directory before creating the offline runtime stack, because the NAS stack intentionally does not depend on public DNS at container start.
- The Q8 model artifact is approximately 714 MB. NeMo-Speech.cpp and the model are downloaded once into persistent storage, validated by the runtime, then reused.

## Deployment

Create a Git-backed Portainer stack from `parakeet/docker-compose.yml`. Enter values from `example.env` as Portainer environment variables. Keep the listener on loopback until an explicitly approved private integration path is available. Do not add a public proxy.

## Validation

Verify all layers before considering a client switch:

1. The Portainer stack is Git-backed and the container is healthy.
2. `GET /health` or `GET /v1/models` succeeds locally in the container.
3. A real multipart `POST /v1/audio/transcriptions` returns non-empty JSON `text`.
4. The persistent data directory includes both the release binary and Parakeet model artifact.
5. Measure cold/warm latency, CPU, resident memory, available RAM, and swap impact while Kokoro remains healthy.
6. Test representative recordings from a real client.

## Rollback

Stop and remove the Git-backed Portainer stack. Retain `${DATA_DIR}` for a later restart, or remove it only after an explicit decision to discard the downloaded runtime and model.
