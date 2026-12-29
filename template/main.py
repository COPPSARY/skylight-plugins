"""Prints one card for Skylight and ends.

All that a card can have: https://github.com/COPPSARY/skylight/blob/main/docs/plugins.md#the-card
"""

import json
import os

# The id of the button or control that was used, if one was, and what the control was set to.
used, value = os.environ.get("SKYLIGHT_ACTION"), os.environ.get("SKYLIGHT_VALUE")
# "size" is in plugin.json as well, so Skylight keeps what is chosen, here and in its settings.
settings = json.loads(os.environ.get("SKYLIGHT_SETTINGS", "{}"))

print(json.dumps({
    "title": "My plugin",
    "text": "You clicked the button" if used == "try" else f"You chose {value}" if used == "size" else "It works",
    "controls": [{"id": "size", "type": "choice", "label": "Size", "options": ["Small", "Large"], "value": settings.get("size", "Small")}],
    "actions": [{"id": "try", "label": "Try me"}],
}))
