# Roblox AI Program

Client-side AI-driven avatar for the Delta executor. The model is a skinned GLB
extracted from a generated Luau module, split at load into rigid bone regions, and
driven by Motor6Ds so an LLM can pose it and glide it around. You are the only one
who sees it.

## Requirements

- Delta executor (Android). Any executor exposing `request`, `readfile`,
  `writefile`, `isfile`, `isfolder`, `makefolder` will work.
- A Groq API key — free at https://console.groq.com/keys
- Optional: a Gemini API key for vision, free at https://aistudio.google.com/apikey

## Setup

1. Copy every `.lua` from this repo into `/Delta/scripts/venice/`.
2. Put your Groq key in `/Delta/scripts/venice/key.txt` — one line, nothing else.
   Optional Gemini key goes in `gemini.txt`.
3. Put the generated model module in the same folder, renamed `model.lua.txt`.
4. Run `extract.lua` once. It writes `assets/model.glb` and four PNGs.
   Delete `model.lua.txt` afterward.
5. Run `main.lua`.

## Updating

`update.lua` pulls the latest `.lua` files. It never touches `key.txt`,
`gemini.txt`, or `assets/`.

## How it works

`glb.lua` parses the GLB straight out of a buffer. `rig.lua` buckets every vertex by
its dominant bone weight into six regions, sub-chunks anything over 15k triangles,
and builds one MeshPart per chunk welded to a Part on a Motor6D. Nothing is
animated: locomotion is pure `CFrame` translation on an anchored root, and limbs
only move when a pose is commanded.

`brain.lua` sends state plus your command to Groq and gets back a JSON action list.
`actions.lua` executes it. If a command is spatial the model emits `{"look":true}`,
which screenshots and asks Gemini what is in view before continuing.

## Models

`llama-3.1-8b-instant` by default, auto-escalating to `llama-3.3-70b-versatile`
after two malformed replies. `REQUEST_GAP` in `config.lua` is the rate-limit
throttle; lower it only after watching your 429 rate.

## Known limits

- Client-side only. Other players see nothing.
- `assets/` is required; the script cannot run without `extract.lua`.
- Meshes over 15k triangles per chunk fail to build. The head and torso are
  sub-chunked for exactly this reason.
