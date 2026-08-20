# Sett repository instructions

## Asset-change delivery rule

Any task that changes a shipped visual asset must also refresh and deliver the phone unlock roadmap before the task is reported complete.

A shipped visual asset change includes additions, replacements, or edits under `Sett/Assets.xcassets/`, plus source-art edits under `tools/builtin-art/` that are packaged into the app. Preview-only or discarded experiments do not trigger delivery.

After all asset edits in the task are finished:

1. Rebuild the stable roadmap artifact by running `python3 tools/build_unlock_roadmap.py` from the repository root.
2. Keep the final PDF at `output/pdf/sett-v51-unlock-roadmap-phone.pdf`.
3. Validate the PDF with `pdfinfo`, render it with Poppler, and visually inspect representative pages containing every changed asset. Do not deliver a PDF with clipping, stale art, unreadable text, broken images, or layout defects.
4. Send that exact PDF once, at the end of the task, to the user's self-iMessage conversation named `Borja Ingle-Fernandez`.
5. Verify that the new attachment appears in the conversation and wait for a Delivered or Read receipt when available.

When one task changes several assets, rebuild and send once after the final asset is ready. Do not send an intermediate PDF after each individual file edit.

Use Codex built-in image generation for generated art. Do not spend Gemini credits unless the user explicitly authorizes Gemini for that task.

If Messages or phone delivery is unavailable, leave the verified PDF at the stable path and clearly report the delivery blocker; do not silently omit the handoff.
