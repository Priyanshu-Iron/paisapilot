"""Make the bundled recordings from the prepared text in shared/voice/voice.json.

They're all computer voices from Bulbul: the made-up expenses that Saaras is asked to transcribe,
and a saved reading of each passage for when there's no gateway. Skips files that already exist.
Makes one billed request for each missing file, with no retries.

    uv run --env-file .env python scripts/make_voice_recordings.py && ../tool/sync_shared.sh
"""

import base64
import json
import os
import sys
from pathlib import Path

from sarvamai import SarvamAI
from sarvamai.core.api_error import ApiError

from paisapilot_gateway.sarvam import SPEAKERS, TEXT_TO_SPEECH_MODEL
from paisapilot_gateway.voice import looks_like_mp3

VOICE = Path(__file__).resolve().parents[2] / "shared" / "voice"
# Not the voices that read the passages, so the samples sound like someone else.
SAMPLE_SPEAKERS = {"en-IN": "dev_en_conversational", "hi-IN": "rahul_hi_conversational"}


def main() -> int:
    key = os.environ.get("SARVAM_API_KEY", "").strip()
    if not key:
        print("SKIPPED: SARVAM_API_KEY is not set. No request was made.")
        return 2
    client = SarvamAI(api_subscription_key=key, timeout=30)
    catalog = json.loads((VOICE / "voice.json").read_text("utf-8"))
    wanted = [
        (s["recording"], s["spoken"], s["language"], SAMPLE_SPEAKERS) for s in catalog["samples"]
    ]
    wanted += [(p["recording"], p["text"], p["language"], SPEAKERS) for p in catalog["passages"]]
    for name, text, language, speakers in wanted:
        if (VOICE / name).exists():
            print(f"{name}: kept")
            continue
        try:
            response = client.text_to_speech.convert(
                text=text,
                language_code=language,
                model=TEXT_TO_SPEECH_MODEL,
                speaker=speakers[language],
                output_audio_codec="mp3",
                request_options={"max_retries": 0},
            )
        except ApiError as error:
            print(f"{name}: FAILED with status {error.status_code}")
            return 1
        audio = base64.b64decode(response.audios[0], validate=True)
        if not looks_like_mp3(audio):
            print(f"{name}: FAILED, not an MP3")
            return 1
        (VOICE / name).write_bytes(audio)
        print(f"{name}: {len(audio):,} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
