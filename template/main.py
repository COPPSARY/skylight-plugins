"""Prints one card for Skylight and ends."""

import json
import os

# The id of the button that was clicked, if one was.
clicked = os.environ.get("SKYLIGHT_ACTION")

print(json.dumps({
    "title": "My plugin",
    "text": "You clicked the button" if clicked == "try" else "It works",
    "actions": [{"id": "try", "label": "Try me"}],
}))
