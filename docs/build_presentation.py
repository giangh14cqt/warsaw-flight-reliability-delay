"""Build the final PowerPoint presentation deck from verified 3-year results."""

from __future__ import annotations

from pathlib import Path

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_AUTO_SHAPE_TYPE, MSO_CONNECTOR
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.util import Inches, Pt


OUT = Path(__file__).with_name("Warsaw_Flight_Reliability_Radar.pptx")

NAVY = RGBColor(11, 31, 51)
BLUE = RGBColor(31, 119, 180)
ORANGE = RGBColor(255, 127, 14)
RED = RGBColor(255, 54, 33)
WHITE = RGBColor(255, 255, 255)
INK = RGBColor(31, 41, 55)
MUTED = RGBColor(91, 105, 121)
PALE = RGBColor(243, 246, 249)
GREEN = RGBColor(33, 150, 83)

DASHBOARD_URL = (
    "https://dbc-70a08e31-3e0a.cloud.databricks.com/dashboardsv3/"
    "01f1f710cc511b2c8e3b91af333b6c3a/published?o=7474654479705134"
)
GENIE_URL = (
    "https://dbc-70a08e31-3e0a.cloud.databricks.com/genie/rooms/"
    "01f1f710cdb51d2d9e43d3a7d52c40d3?o=7474654479705134"
)


def add_text(slide, text, x, y, w, h, size=20, color=INK, bold=False, align=PP_ALIGN.LEFT):
    box = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    frame = box.text_frame
    frame.clear()
    frame.word_wrap = True
    frame.vertical_anchor = MSO_ANCHOR.MIDDLE
    paragraph = frame.paragraphs[0]
    paragraph.alignment = align
    run = paragraph.add_run()
    run.text = text
    run.font.name = "Aptos"
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.color.rgb = color
    return box


def add_bullets(slide, items, x, y, w, h, size=20, color=INK):
    box = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    frame = box.text_frame
    frame.clear()
    frame.word_wrap = True
    for index, item in enumerate(items):
        paragraph = frame.paragraphs[0] if index == 0 else frame.add_paragraph()
        paragraph.text = f"• {item}"
        paragraph.level = 0
        paragraph.font.name = "Aptos"
        paragraph.font.size = Pt(size)
        paragraph.font.color.rgb = color
        paragraph.space_after = Pt(11)
    return box


def add_card(slide, title, value, x, y, w, h, accent=BLUE, subtitle=None):
    shape = slide.shapes.add_shape(
        MSO_AUTO_SHAPE_TYPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h)
    )
    shape.fill.solid()
    shape.fill.fore_color.rgb = WHITE
    shape.line.color.rgb = accent
    shape.line.width = Pt(2)
    add_text(slide, title, x + 0.18, y + 0.12, w - 0.36, 0.36, 13, MUTED, True)
    add_text(slide, value, x + 0.18, y + 0.45, w - 0.36, 0.62, 25, accent, True)
    if subtitle:
        add_text(slide, subtitle, x + 0.18, y + 1.03, w - 0.36, h - 1.12, 11, MUTED)
    return shape


def add_title(slide, title, subtitle=None):
    add_text(slide, title, 0.65, 0.35, 12.0, 0.65, 27, NAVY, True)
    line = slide.shapes.add_shape(
        MSO_AUTO_SHAPE_TYPE.RECTANGLE, Inches(0.65), Inches(1.05), Inches(1.25), Inches(0.05)
    )
    line.fill.solid()
    line.fill.fore_color.rgb = RED
    line.line.fill.background()
    if subtitle:
        add_text(slide, subtitle, 2.05, 0.88, 10.4, 0.35, 12, MUTED)


def add_footer(slide, number):
    add_text(slide, "Warsaw Flight Reliability & Delay Radar", 0.65, 7.12, 5.2, 0.2, 9, MUTED)
    add_text(slide, str(number), 12.1, 7.12, 0.55, 0.2, 9, MUTED, align=PP_ALIGN.RIGHT)


def add_link(slide, label, url, x, y, w, h, accent=BLUE):
    box = add_text(slide, label, x, y, w, h, 16, accent, True, PP_ALIGN.CENTER)
    box.text_frame.paragraphs[0].runs[0].hyperlink.address = url
    return box


def blank_slide(prs):
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    bg = slide.background.fill
    bg.solid()
    bg.fore_color.rgb = PALE
    return slide


def build() -> None:
    prs = Presentation()
    prs.slide_width = Inches(13.333)
    prs.slide_height = Inches(7.5)

    slide = blank_slide(prs)
    banner = slide.shapes.add_shape(
        MSO_AUTO_SHAPE_TYPE.RECTANGLE, Inches(0), Inches(0), Inches(13.333), Inches(7.5)
    )
    banner.fill.solid()
    banner.fill.fore_color.rgb = NAVY
    banner.line.fill.background()
    add_text(slide, "WARSAW", 0.8, 1.0, 4.0, 0.5, 18, ORANGE, True)
    add_text(slide, "Flight Reliability\n& Delay Radar", 0.8, 1.55, 8.5, 1.7, 42, WHITE, True)
    add_text(slide, "WAW · WMI  |  Delta Lake · AI/BI Dashboard · Genie", 0.85, 3.5, 9.4, 0.55, 18, WHITE)
    add_text(slide, "University of Warsaw · Big Data Analytics in the AI Era", 0.85, 5.85, 8.6, 0.4, 14, WHITE)
    add_text(slide, "2026", 11.25, 5.7, 1.2, 0.7, 30, ORANGE, True, PP_ALIGN.RIGHT)

    slide = blank_slide(prs)
    add_title(slide, "The traveler problem", "A student booking from Warsaw cannot see the historical delay risk")
    add_bullets(
        slide,
        [
            "Which Warsaw airport and route is more reliable?",
            "How much do fog, storms, wind and snow change delay risk?",
            "Do late-evening departures accumulate more operational delay?",
            "Can a traveler ask these questions in natural language?",
        ],
        0.9,
        1.5,
        6.1,
        4.7,
        22,
    )
    add_card(slide, "AIRPORTS", "WAW + WMI", 7.55, 1.55, 2.25, 1.5, BLUE, "Chopin and Modlin")
    add_card(slide, "SOURCES", "3", 10.05, 1.55, 2.25, 1.5, ORANGE, "Flights, ATFM, METAR")
    add_card(slide, "OUTPUT", "BI + AI", 7.55, 3.35, 2.25, 1.5, GREEN, "Dashboard and Genie")
    add_card(slide, "DECISION", "Lower risk", 10.05, 3.35, 2.25, 1.5, RED, "Before booking")
    add_footer(slide, 2)

    slide = blank_slide(prs)
    add_title(slide, "Medallion architecture", "One governed path from public data to traveler-facing insight")
    stages = [
        ("Public sources", "OPDI · Eurocontrol · METAR", NAVY),
        ("Bronze", "Raw files + Delta", ORANGE),
        ("Silver", "Clean · UTC · weather join", BLUE),
        ("Gold", "Reliable business KPIs", GREEN),
        ("Consumption", "Dashboard · Genie", RED),
    ]
    xs = [0.55, 3.1, 5.65, 8.2, 10.75]
    for index, ((title, sub, color), x) in enumerate(zip(stages, xs)):
        shape = slide.shapes.add_shape(
            MSO_AUTO_SHAPE_TYPE.ROUNDED_RECTANGLE, Inches(x), Inches(2.25), Inches(2.05), Inches(1.55)
        )
        shape.fill.solid()
        shape.fill.fore_color.rgb = WHITE
        shape.line.color.rgb = color
        shape.line.width = Pt(2.5)
        add_text(slide, title, x + 0.1, 2.43, 1.85, 0.38, 17, color, True, PP_ALIGN.CENTER)
        add_text(slide, sub, x + 0.12, 2.92, 1.81, 0.55, 11, MUTED, False, PP_ALIGN.CENTER)
        if index < len(stages) - 1:
            arrow = slide.shapes.add_connector(
                MSO_CONNECTOR.STRAIGHT, Inches(x + 2.06), Inches(3.02), Inches(x + 2.47), Inches(3.02)
            )
            arrow.line.color.rgb = MUTED
            arrow.line.width = Pt(2)
    add_text(slide, "Unity Catalog + Delta Lake", 4.0, 4.55, 5.35, 0.55, 21, NAVY, True, PP_ALIGN.CENTER)
    add_text(slide, "Idempotent ingestion · explicit quality logs · reproducible SQL models", 2.25, 5.2, 8.85, 0.5, 15, MUTED, False, PP_ALIGN.CENTER)
    add_footer(slide, 3)

    slide = blank_slide(prs)
    add_title(slide, "Verified three-year scale", "Full backfill: 2023-01 through 2025-12")
    add_card(slide, "BRONZE FLIGHTS", "46.4M", 0.8, 1.55, 2.75, 1.7, ORANGE, "36 monthly Parquet files")
    add_card(slide, "WARSAW FLIGHTS", "594,771", 3.75, 1.55, 2.75, 1.7, BLUE, "Cleaned and enriched")
    add_card(slide, "METAR OBS.", "105,174", 6.7, 1.55, 2.75, 1.7, GREEN, "30-minute runway weather")
    add_card(slide, "WEATHER MATCH", "100%", 9.65, 1.55, 2.75, 1.7, RED, "As-of join coverage")
    add_bullets(
        slide,
        [
            "Two Warsaw airports: EPWA/WAW and EPMO/WMI",
            "Flight events normalized to UTC with Europe/Warsaw local-hour dimensions",
            "Official Eurocontrol ATFM causes stay at airport level, not on each flight",
        ],
        1.0,
        4.0,
        11.3,
        2.1,
        20,
    )
    add_footer(slide, 4)

    slide = blank_slide(prs)
    add_title(slide, "Engineering challenges solved", "The value is in the pipeline, not only the charts")
    add_card(slide, "SCHEMA DRIFT", "0 lost rows", 0.8, 1.45, 3.7, 1.55, ORANGE, "Coalesced rescued TIMESTAMP fields after Sep 2025")
    add_card(slide, "ENCODING", "Latin-1 → UTF-8", 4.82, 1.45, 3.7, 1.55, BLUE, "Preserved European airport names")
    add_card(slide, "TEMPORAL JOIN", "~31B → 9.9s", 8.84, 1.45, 3.7, 1.55, GREEN, "2-hour bucket hash equi-join")
    add_card(slide, "TIME", "UTC + CET/CEST", 0.8, 3.45, 3.7, 1.55, BLUE, "DST-aware local departure hour")
    add_card(slide, "SCHEDULE QUIRK", "Callsign + weekday", 4.82, 3.45, 3.7, 1.55, RED, "Avoided false multi-hour Ryanair delays")
    add_card(slide, "QUALITY", "PASS", 8.84, 3.45, 3.7, 1.55, GREEN, "Gold assertions and metric-view query")
    add_text(slide, "Every transformation is idempotent and can be rebuilt from the raw Volume.", 1.0, 5.65, 11.3, 0.55, 18, NAVY, True, PP_ALIGN.CENTER)
    add_footer(slide, 5)

    slide = blank_slide(prs)
    add_title(slide, "Methodology and limitations", "Transparent definitions make the results defensible")
    add_bullets(
        slide,
        [
            "est_delay_min compares a flight with the usual time for that callsign. It is not the airline timetable.",
            "On time means estimated delay of 15 minutes or less. A delay of exactly 15 minutes still counts as on time.",
            "Official ATFM minutes stay in a separate airport table. They are not added onto the flight delay.",
            "When several rows are combined, the percentage is recalculated from the flight counts. Percentages are not averaged.",
            "A route or airline is ranked only when it has at least 30 scored flights.",
        ],
        0.9,
        1.45,
        11.55,
        4.6,
        19,
    )
    add_text(slide, "Full 2023–2025 Lakehouse verified: 46.4M Bronze → 594.8K Silver → 346.7K scored flights.", 1.0, 6.15, 11.3, 0.55, 18, GREEN, True, PP_ALIGN.CENTER)
    add_footer(slide, 6)

    slide = blank_slide(prs)
    add_title(slide, "On a normal day the airports are close", "Scored commercial flights, departures and arrivals, 2023-2025")
    add_card(slide, "WAW OTP", "70.4%", 0.8, 1.6, 3.7, 1.85, BLUE, "Chopin, 319,318 scored flights")
    add_card(slide, "WMI OTP", "69.4%", 4.82, 1.6, 3.7, 1.85, ORANGE, "Modlin, 27,383 scored flights")
    add_card(slide, "SCORED FLIGHTS", "346,701", 8.84, 1.6, 3.7, 1.85, GREEN, "Commercial flights with an estimated delay")
    add_text(slide, "The gap is about one percentage point. Weather is where the two airports separate.", 1.0, 4.3, 11.3, 0.7, 22, NAVY, True, PP_ALIGN.CENTER)
    add_text(slide, "OTP is the share of flights delayed by 15 minutes or less.", 1.0, 5.15, 11.3, 0.45, 16, MUTED, False, PP_ALIGN.CENTER)
    add_footer(slide, 7)

    slide = blank_slide(prs)
    add_title(slide, "What the full run reveals", "Snow and storms raise the share of flights delayed more than 15 minutes")
    add_card(slide, "WAW · SNOW/ICE", "52.0%", 0.75, 1.45, 3.85, 1.7, BLUE, "Delayed >15 min, up from 28.6%")
    add_card(slide, "WMI · SNOW/ICE", "56.2%", 4.75, 1.45, 3.85, 1.7, ORANGE, "Delayed >15 min, up from 29.6%")
    add_card(slide, "WMI · THUNDERSTORM", "56.8% delayed", 8.75, 1.45, 3.85, 1.7, RED, "42.5 min average · 103 min P90")
    add_text(slide, "Thunderstorms hit WMI harder", 1.0, 3.85, 5.4, 0.55, 25, NAVY, True)
    add_text(slide, "WAW: 44.2% delayed · 21.2 min average · 49 min P90", 1.0, 4.45, 7.6, 0.45, 18, MUTED)
    add_text(slide, "Interpretation", 1.0, 5.3, 2.0, 0.4, 16, RED, True)
    add_text(slide, "Both airports get worse in bad weather. Modlin's delays run longer, especially in thunderstorms.", 2.7, 5.17, 9.6, 0.65, 18, INK)
    add_footer(slide, 8)

    slide = blank_slide(prs)
    add_title(slide, "Interactive AI/BI Dashboard", "Three pages aligned to the core business questions")
    add_card(slide, "01", "Executive Overview", 0.85, 1.45, 3.7, 2.05, BLUE, "Weighted OTP KPIs and official ATFM trend")
    add_card(slide, "02", "Weather Impact", 4.82, 1.45, 3.7, 2.05, ORANGE, "Delay rate and average delay by hazard")
    add_card(slide, "03", "Route and time", 8.79, 1.45, 3.7, 2.05, GREEN, "Busiest routes and delay by local hour")
    add_link(slide, "OPEN PUBLISHED DASHBOARD", DASHBOARD_URL, 3.65, 4.3, 6.0, 0.7, BLUE)
    add_text(slide, "All six dataset queries were validated against the SQL warehouse before publication.", 1.25, 5.35, 10.8, 0.55, 17, MUTED, False, PP_ALIGN.CENTER)
    add_footer(slide, 9)

    slide = blank_slide(prs)
    add_title(slide, "Conversational analytics with Genie", "Business language grounded in a governed metric view")
    add_bullets(
        slide,
        [
            "Morning Warsaw → London reliability in winter",
            "Modlin vs Chopin during fog",
            "Top airlines from WAW after 18:00",
        ],
        0.9,
        1.5,
        6.1,
        2.7,
        21,
    )
    add_card(slide, "CHECKED", "3 questions", 7.55, 1.55, 2.25, 1.55, GREEN, "Each one has a tested SQL query")
    add_card(slide, "GUARDRAIL", "≥30 flights", 10.05, 1.55, 2.25, 1.55, ORANGE, "Before ranking")
    add_text(slide, "The agent keeps flight reliability separate from official ATFM causes.", 7.45, 3.55, 4.95, 0.75, 17, NAVY, True, PP_ALIGN.CENTER)
    add_link(slide, "OPEN GENIE SPACE", GENIE_URL, 3.65, 5.25, 6.0, 0.7, BLUE)
    add_footer(slide, 10)

    slide = blank_slide(prs)
    shape = slide.shapes.add_shape(
        MSO_AUTO_SHAPE_TYPE.RECTANGLE, Inches(0), Inches(0), Inches(13.333), Inches(7.5)
    )
    shape.fill.solid()
    shape.fill.fore_color.rgb = NAVY
    shape.line.fill.background()
    add_text(slide, "From 46.4M raw rows\nto one traveler question", 1.0, 1.35, 11.3, 1.7, 39, WHITE, True, PP_ALIGN.CENTER)
    add_text(slide, "Bronze → Silver → Gold → Dashboard + Genie", 2.15, 3.55, 9.0, 0.65, 22, ORANGE, True, PP_ALIGN.CENTER)
    add_text(slide, "Questions?", 4.65, 5.25, 4.0, 0.8, 30, WHITE, True, PP_ALIGN.CENTER)

    prs.save(OUT)
    print(f"Created {OUT}")


if __name__ == "__main__":
    build()
