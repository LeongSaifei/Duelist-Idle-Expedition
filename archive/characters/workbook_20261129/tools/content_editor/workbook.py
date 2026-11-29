"""Edit one official name while preserving the other workbook parts."""

import io
import re
import sys
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET
from xml.sax.saxutils import escape

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "sprite_cleanup"))
import sync_character_names as sync

SOURCE = sync.SOURCE.relative_to(sync.ROOT).as_posix()


def rename(root, original, key, name):
    output = io.BytesIO()
    ns = sync.NS
    edits = 0
    with (
        zipfile.ZipFile(io.BytesIO(original)) as book,
        zipfile.ZipFile(output, "w") as updated,
    ):
        shared = []
        if "xl/sharedStrings.xml" in book.namelist():
            shared = [
                "".join(t.text or "" for t in item.findall(".//m:t", ns))
                for item in ET.fromstring(book.read("xl/sharedStrings.xml"))
            ]

        def value(cell):
            if cell is None:
                return ""
            if cell.get("t") == "s":
                return shared[int(cell.findtext("m:v", namespaces=ns))]
            return "".join(cell.itertext())

        for part in book.infolist():
            content = book.read(part)
            if re.fullmatch(r"xl/worksheets/sheet\d+\.xml", part.filename):
                rows = ET.fromstring(content).findall(".//m:sheetData/m:row", ns)
                for row in rows:
                    cells = {
                        re.sub(r"\d+", "", c.get("r")): c
                        for c in row.findall("m:c", ns)
                    }
                    if value(cells.get("F")) != key:
                        continue
                    ref = cells["D"].get("r")
                    # Retain style and row XML, and use an inline string so shared strings stay intact.
                    pattern = rf'(<(?:\w+:)?c\b[^>]*\br="{ref}"[^>]*>).*?</(?:\w+:)?c>'

                    def replace(match):
                        start = (
                            re.sub(r'\s+t="[^"]*"', "", match[1])[:-1]
                            + ' t="inlineStr">'
                        )
                        prefix = (
                            start[1 : start.index(":") + 1]
                            if re.match(r"<\w+:", start)
                            else ""
                        )
                        return f"{start}<{prefix}is><{prefix}t>{escape(name)}</{prefix}t></{prefix}is></{prefix}c>"

                    xml, count = re.subn(pattern, replace, content.decode(), flags=re.S)
                    edits += count
                    content = xml.encode()
            updated.writestr(part, content)
    if edits != 1:
        raise ValueError("工作簿中应有且只有一行与此外观 ID 对应")
    modified = output.getvalue()
    generated = sync.render(root, modified)
    return modified, generated
