"""Publication shared by all editor save routes."""

import difflib

TERM_FILES = {
    "data/bag_shop.json", "data/camp_npcs.json", "data/characters.json", "data/occasions.json",
    "data/game_balance.json", "data/expedition/campaign.json", "data/terms.json", "data/forge_workshop.json",
}


def include_glossary(store, raw, changes):
    from copy_terms import read_terms
    from glossary_markdown import DOCUMENT, render

    file = store.root / DOCUMENT
    if not TERM_FILES.intersection(changes) or not file.is_file():
        return
    original = file.read_bytes()

    def read_text(path):
        if path in changes:
            content = changes[path]
            return content.decode() if isinstance(content, bytes) else content
        if path not in raw:
            raw[path] = (store.root / path).read_bytes()
        return raw[path].decode()

    terms = read_terms(store.root, read_text)
    output, errors = render(store.root, original.decode(), terms, write=True, read_text=read_text)
    if errors:
        raise ValueError("\n".join(errors))
    if output.encode() != original:
        raw[DOCUMENT] = original
        changes[DOCUMENT] = output



def prepare(store, request):
    raw, changes, diff = store.proposal(request)
    include_glossary(store, raw, changes)
    from glossary_markdown import DOCUMENT
    if DOCUMENT in changes:
        diff += "".join(difflib.unified_diff(
            raw[DOCUMENT].decode().splitlines(True), changes[DOCUMENT].splitlines(True),
            DOCUMENT, DOCUMENT,
        ))
    return raw, changes, diff
