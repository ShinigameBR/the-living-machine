#!/usr/bin/env python3
"""Converte docs/GDD.md em PDF (A4) usando ReportLab.

Uso:
    python tools/build_gdd_pdf.py

Requer reportlab (já instalado no ambiente) e gera
docs/TheLivingMachine_GDD.pdf.
"""

from __future__ import annotations

import re
from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (
    BaseDocTemplate,
    Frame,
    HRFlowable,
    PageTemplate,
    Paragraph,
    Spacer,
    Table,
    TableStyle,
)

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "docs" / "GDD.md"
TARGET = ROOT / "docs" / "TheLivingMachine_GDD.pdf"

FONT_DIR = Path("C:/Windows/Fonts")
FONT_REGULAR = FONT_DIR / "arial.ttf"
FONT_BOLD = FONT_DIR / "arialbd.ttf"
FONT_ITALIC = FONT_DIR / "ariali.ttf"
FONT_BOLD_ITALIC = FONT_DIR / "arialbi.ttf"

if FONT_REGULAR.exists() and FONT_BOLD.exists():
    pdfmetrics.registerFont(TTFont("DocSans", str(FONT_REGULAR)))
    pdfmetrics.registerFont(TTFont("DocSans-Bold", str(FONT_BOLD)))
    pdfmetrics.registerFont(
        TTFont("DocSans-Italic", str(FONT_ITALIC if FONT_ITALIC.exists() else FONT_REGULAR))
    )
    pdfmetrics.registerFont(
        TTFont(
            "DocSans-BoldItalic",
            str(FONT_BOLD_ITALIC if FONT_BOLD_ITALIC.exists() else FONT_BOLD),
        )
    )
    pdfmetrics.registerFontFamily(
        "DocSans",
        normal="DocSans",
        bold="DocSans-Bold",
        italic="DocSans-Italic",
        boldItalic="DocSans-BoldItalic",
    )
    SANS = "DocSans"
    SANS_BOLD = "DocSans-Bold"
else:  # fallback para qualquer ambiente sem Arial
    SANS = "Helvetica"
    SANS_BOLD = "Helvetica-Bold"

MARGIN_X = 2.0 * cm
MARGIN_TOP = 1.8 * cm
MARGIN_BOTTOM = 1.8 * cm
CONTENT_WIDTH = A4[0] - 2 * MARGIN_X

BODY_SIZE = 9.0
BODY_LEADING = 11.8


def inline(text: str) -> str:
    text = text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    text = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", text)
    text = re.sub(r"(?<!\*)\*(?!\*)(.+?)(?<!\*)\*(?!\*)", r"<i>\1</i>", text)
    text = re.sub(r"`(.+?)`", r'<font face="Courier" size="8">\1</font>', text)
    text = re.sub(r"\[(.+?)\]\((.+?)\)", r'<link href="\2" color="#1f4e79">\1</link>', text)
    text = text.replace("\n", "<br/>")
    return text


def parse(markdown: str) -> list[tuple]:
    lines = markdown.splitlines()
    blocks: list[tuple] = []
    i = 0
    while i < len(lines):
        raw = lines[i]
        line = raw.strip()

        if not line:
            i += 1
            continue

        if line.startswith("#"):
            level = len(line) - len(line.lstrip("#"))
            blocks.append(("h", level, line[level:].strip()))
            i += 1
            continue

        if line == "---":
            blocks.append(("hr",))
            i += 1
            continue

        if line.startswith("|"):
            rows: list[list[str]] = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                cells = [c.strip() for c in lines[i].strip().strip("|").split("|")]
                if not all(re.fullmatch(r":?-{2,}:?", c) for c in cells):
                    rows.append(cells)
                i += 1
            blocks.append(("table", rows))
            continue

        if line.startswith("- "):
            items: list[str] = []
            while i < len(lines) and lines[i].strip().startswith("- "):
                items.append(lines[i].strip()[2:].strip())
                i += 1
            blocks.append(("ul", items))
            continue

        ordered = re.match(r"^\d+\.\s+(.*)$", line)
        if ordered:
            items = []
            while i < len(lines):
                match = re.match(r"^\d+\.\s+(.*)$", lines[i].strip())
                if not match:
                    break
                items.append(match.group(1).strip())
                i += 1
            blocks.append(("ol", items))
            continue

        para: list[str] = []
        while i < len(lines):
            candidate = lines[i]
            stripped = candidate.strip()
            if not stripped:
                break
            if stripped.startswith(("#", "|", "- ")) or stripped == "---":
                break
            if re.match(r"^\d+\.\s+", stripped):
                break
            para.append(candidate.rstrip("\n"))
            i += 1
        blocks.append(("p", para))

    return blocks


def build_styles() -> dict[str, ParagraphStyle]:
    base = getSampleStyleSheet()["BodyText"]
    body = ParagraphStyle(
        "Body",
        parent=base,
        fontName=SANS,
        fontSize=BODY_SIZE,
        leading=BODY_LEADING,
        alignment=TA_LEFT,
        spaceAfter=2.8,
        textColor=colors.HexColor("#1b1b1b"),
    )
    bullet = ParagraphStyle(
        "Bullet",
        parent=body,
        leftIndent=12,
        bulletIndent=2,
        spaceAfter=1.3,
    )
    cell = ParagraphStyle(
        "Cell",
        parent=body,
        fontSize=7.9,
        leading=9.4,
        spaceAfter=0,
    )
    cell_head = ParagraphStyle("CellHead", parent=cell, fontName=SANS_BOLD)
    return {
        "body": body,
        "bullet": bullet,
        "cell": cell,
        "cell_head": cell_head,
        "title": ParagraphStyle(
            "Title",
            parent=body,
            fontName=SANS_BOLD,
            fontSize=22,
            leading=25,
            textColor=colors.HexColor("#2c3a33"),
            spaceAfter=4,
        ),
        "subtitle": ParagraphStyle(
            "Subtitle",
            parent=body,
            fontSize=10,
            leading=13,
            textColor=colors.HexColor("#4c5a53"),
            spaceAfter=8,
        ),
        "h2": ParagraphStyle(
            "H2",
            parent=body,
            fontName=SANS_BOLD,
            fontSize=12.6,
            leading=15,
            textColor=colors.HexColor("#2c3a33"),
            spaceBefore=6,
            spaceAfter=2.6,
        ),
        "h3": ParagraphStyle(
            "H3",
            parent=body,
            fontName=SANS_BOLD,
            fontSize=10.4,
            leading=12.6,
            textColor=colors.HexColor("#3d4a43"),
            spaceBefore=4,
            spaceAfter=1.6,
        ),
    }


def make_table(rows: list[list[str]], styles: dict) -> Table | None:
    if not rows:
        return None
    columns = max(len(row) for row in rows)
    rows = [row + [""] * (columns - len(row)) for row in rows]

    widths = []
    for col in range(columns):
        longest = max(len(re.sub(r"[*`\[\]()]", "", row[col])) for row in rows)
        widths.append(min(max(longest, 8), 72))
    total = float(sum(widths))
    widths = [CONTENT_WIDTH * w / total for w in widths]

    data = []
    for row_index, row in enumerate(rows):
        style = styles["cell_head"] if row_index == 0 else styles["cell"]
        data.append([Paragraph(inline(value), style) for value in row])

    table = Table(data, colWidths=widths, repeatRows=1, hAlign="LEFT")
    table.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#e6e9e5")),
                ("TEXTCOLOR", (0, 0), (-1, 0), colors.HexColor("#1f2a25")),
                ("GRID", (0, 0), (-1, -1), 0.35, colors.HexColor("#b9c0b9")),
                ("VALIGN", (0, 0), (-1, -1), "TOP"),
                ("LEFTPADDING", (0, 0), (-1, -1), 3.5),
                ("RIGHTPADDING", (0, 0), (-1, -1), 3.5),
                ("TOPPADDING", (0, 0), (-1, -1), 2.2),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 2.2),
                ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#f6f7f5")]),
            ]
        )
    )
    return table


def decorate(canvas, doc) -> None:
    canvas.saveState()
    canvas.setFont(SANS, 7.5)
    canvas.setFillColor(colors.HexColor("#6b756e"))
    canvas.drawString(MARGIN_X, 1.05 * cm, "The Living Machine — Documento de design (GDD)")
    canvas.drawRightString(A4[0] - MARGIN_X, 1.05 * cm, f"pág. {doc.page}")
    canvas.setStrokeColor(colors.HexColor("#c7cdc6"))
    canvas.setLineWidth(0.4)
    canvas.line(MARGIN_X, 1.35 * cm, A4[0] - MARGIN_X, 1.35 * cm)
    canvas.restoreState()


def main() -> None:
    styles = build_styles()
    blocks = parse(SOURCE.read_text(encoding="utf-8"))

    doc = BaseDocTemplate(
        str(TARGET),
        pagesize=A4,
        leftMargin=MARGIN_X,
        rightMargin=MARGIN_X,
        topMargin=MARGIN_TOP,
        bottomMargin=MARGIN_BOTTOM,
        title="The Living Machine — GDD",
        author="The Living Machine",
        subject="Documento de design — protótipo procedural em Godot",
    )
    frame = Frame(
        MARGIN_X,
        MARGIN_BOTTOM,
        CONTENT_WIDTH,
        A4[1] - MARGIN_TOP - MARGIN_BOTTOM,
        id="content",
    )
    doc.addPageTemplates([PageTemplate(id="page", frames=[frame], onPage=decorate)])

    story: list = []
    for index, block in enumerate(blocks):
        kind = block[0]
        if kind == "h":
            level, text = block[1], block[2]
            if level == 1:
                story.append(Paragraph(inline(text).upper(), styles["title"]))
                story.append(Paragraph("Protótipo de exploração procedural em Godot 4.7.2", styles["subtitle"]))
            elif level == 2:
                story.append(Paragraph(inline(text), styles["h2"]))
            else:
                story.append(Paragraph(inline(text), styles["h3"]))
        elif kind == "hr":
            story.append(Spacer(1, 3))
            story.append(HRFlowable(width="100%", thickness=0.6, color=colors.HexColor("#a9b2aa")))
            story.append(Spacer(1, 5))
        elif kind == "p":
            lines = block[1]
            pieces: list[str] = []
            for line in lines:
                pieces.append(line.strip())
                pieces.append("\n" if line.endswith("  ") else " ")
            joined = "".join(pieces).rstrip()
            story.append(Paragraph(inline(joined), styles["body"]))
        elif kind == "ul":
            for item in block[1]:
                story.append(Paragraph(inline(item), styles["bullet"], bulletText="•"))
        elif kind == "ol":
            for number, item in enumerate(block[1], start=1):
                story.append(
                    Paragraph(inline(item), styles["bullet"], bulletText=f"{number}.")
                )
        elif kind == "table":
            table = make_table(block[1], styles)
            if table is not None:
                story.append(Spacer(1, 2))
                story.append(table)
                story.append(Spacer(1, 6))

    doc.build(story)
    print(f"PDF gerado: {TARGET}")


if __name__ == "__main__":
    main()
