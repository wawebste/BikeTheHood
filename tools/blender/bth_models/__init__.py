"""Bike the Hood model generators.

Each group of models lives in its own file (street_details.py now; people,
places, mini-game props and riders later). A model is a function marked with
@model("file_name", group="..."). It gets a kit.Model to fill and returns it.

To add a new group: make a new file here, mark its functions with @model,
and add the file's name to GROUP_FILES below.
"""

import importlib

MODELS = {}  # name -> (group, function, notes)

GROUP_FILES = ["street_details", "places", "autumn_street", "craftsman", "photo_street", "roads", "people", "houses", "cars", "yard_life", "construction", "seasonal", "life", "quests"]


def model(name, group, notes=""):
    def register(fn):
        MODELS[name] = (group, fn, notes)
        return fn
    return register


def load_all():
    for mod in GROUP_FILES:
        m = importlib.import_module(f"{__name__}.{mod}")
        importlib.reload(m)  # pick up edits when re-run from Blender's Scripting tab
    return MODELS
