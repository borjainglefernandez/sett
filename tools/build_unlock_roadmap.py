#!/usr/bin/env python3
"""Build the phone-first Sett v5.1 unlock roadmap PDF from live repo sources."""

from __future__ import annotations

import hashlib
import json
import re
import unicodedata
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageOps
from reportlab.lib.colors import Color, HexColor, white
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

from build_zenith_variants import render_zenith_rank


ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "Sett" / "Assets.xcassets"
CHART = ROOT / "docs" / "badge-unlock-chart.md"
CATALOG = ROOT / "docs" / "badge-catalog-v51-table.md"
CONFIG = ROOT / "SettCore" / "Sources" / "SettCore" / "Progression" / "progression_config.json"
TMP = ROOT / "tmp" / "pdfs" / "unlock-roadmap-assets"
OUT = ROOT / "output" / "pdf" / "sett-v51-unlock-roadmap-phone.pdf"

PAGE_W, PAGE_H = 540, 960
MARGIN = 24

VOID = HexColor("#070512")
INK = HexColor("#F3F6FA")
MUTED = HexColor("#9CA8B7")
CYAN = HexColor("#64D2FF")
CYAN_CORE = HexColor("#B8FAFF")
GOLD = HexColor("#F5A623")
GOLD_PALE = HexColor("#FFD34D")
GREEN = HexColor("#46E0A0")
STEEL = HexColor("#7FA8E0")
RED = HexColor("#FF5A3C")
CARD = HexColor("#101522")
CARD_2 = HexColor("#151C2A")
LINE = HexColor("#253246")

TIER_COLORS = {
    "bronze": HexColor("#B8773B"),
    "silver": HexColor("#B8C6D6"),
    "gold": GOLD,
    "legendary": HexColor("#B8FAFF"),
}
TIER_ORDER = ["bronze", "silver", "gold", "legendary"]

PATRONS = [
    {"name": "Vego", "key": "vego", "title": "Vego, the Ember Prince", "domain": "records / strength", "realm": "The Ember Throne", "accent": "#64D2FF"},
    {"name": "Barok", "key": "barok", "title": "Barok, the Mountain", "domain": "productive capacity", "realm": "The Atlas Quarry", "accent": "#9FB7C8"},
    {"name": "Nyra Voss", "key": "nyra", "title": "Nyra Voss, the Tireless", "domain": "consistency", "realm": "The Clockspire", "accent": "#7FE3FF"},
    {"name": "Torren Vex", "key": "torren", "title": "Torren Vex, the Stern Mentor", "domain": "goals / called shots", "realm": "The Rangefinder Plateau", "accent": "#64D2FF"},
    {"name": "Luma Q.", "key": "luma", "title": "Luma Q., the Genius Engineer", "domain": "recovery", "realm": "The Stillwater", "accent": "#63E0C8"},
    {"name": "Gosi", "key": "gosi", "title": "Gosi, the Bottomless", "domain": "variety / breadth", "realm": "The Arsenal Vault", "accent": "#7FE3FF"},
    {"name": "Zyn", "key": "zyn", "title": "Zyn, the Hidden-Power Kid", "domain": "momentum / comeback", "realm": "The Ashreturn", "accent": "#8E86FF"},
    {"name": "Orin", "key": "orin", "title": "Orin, the Compass", "domain": "phase Passages / global strength", "realm": "The Meridian", "accent": "#64D2FF"},
]
PATRON_BY_NAME = {p["name"]: p for p in PATRONS}

PATRON_GUIDES = {
    "vego": {
        "summary": "Beat your own verified numbers. Vego rewards decisive records, broader mastery, and strength that keeps moving.",
        "lanes": "Forms: record milestones  /  Scouters: deeper mastery  /  Realms: durable record breadth",
        "tip": "Repeat the same lifts long enough to create trustworthy baselines; substitutions begin neutral.",
        "pages": "14-18",
    },
    "barok": {
        "summary": "Build productive capacity. Barok measures useful work per set, balanced enabled-group training, and solid weeks.",
        "lanes": "Forms: work per set  /  Scouters: Balanced Cycles  /  Realms: Solid Weeks",
        "tip": "Exercise swaps cannot inflate like-for-like productivity, and disabled groups never penalize you.",
        "pages": "19-23",
    },
    "nyra": {
        "summary": "Keep showing up. Nyra turns qualifying training days into Active Weeks, Rhythm Blocks, and long reliability windows.",
        "lanes": "Forms: Active Weeks  /  Scouters: Rhythm Blocks  /  Realms: reliability windows",
        "tip": "No workout plan is required; missed weeks delay progress without deleting banked weeks or blocks.",
        "pages": "24-28",
    },
    "torren": {
        "summary": "Call the number before you hit it. Torren rewards targets that are declared, pursued, and landed across your enabled regions.",
        "lanes": "Forms: called-shot milestones  /  Scouters: precision  /  Realms: sustained target practice",
        "tip": "A call is an exercise-specific target set above a frozen prior best; editing it restarts its evidence window.",
        "pages": "29-33",
    },
    "luma": {
        "summary": "Make recovery productive. Luma counts rested returns, deliberate recovery cycles, and repeatable recovery weeks.",
        "lanes": "Forms: Rested Workouts  /  Scouters: Recovery Cycles  /  Realms: Recovery Weeks",
        "tip": "A marked deload may be a full week off; sleep data and a formal workout plan are never required.",
        "pages": "34-38",
    },
    "gosi": {
        "summary": "Build a deep, balanced arsenal. Gosi rewards repeated exercise use and complete coverage of only the groups you enable.",
        "lanes": "Forms: Arsenal Marks  /  Scouters: Coverage Weeks  /  Realms: Coverage Blocks",
        "tip": "Weight, PRs, rep ranges, a fixed roster, and a minimum enabled-group count do not matter.",
        "pages": "39-43",
    },
    "zyn": {
        "summary": "Keep the current moving forward. Zyn compares established exercises only with themselves and rewards repeatable progress.",
        "lanes": "Forms: Forward Sessions  /  Scouters: Forward Weeks  /  Realms: Current Blocks",
        "tip": "One forward session is enough inside a judgeable week; plateaus, new exercises, and program changes remain fair.",
        "pages": "44-48",
    },
    "orin": {
        "summary": "Choose Bulk, Maintain, or Cut and complete plan-free Passages while global strength fits that direction.",
        "lanes": "Forms: departures  /  Scouters: 4-week bearings  /  Realms: 8-week landfalls",
        "tip": "Maintain works for anyone without a formal plan; Headwinds retries every two Active Weeks and never resets the voyage.",
        "pages": "49-54",
    },
}

# Every badge classified RETUNE by the full-coverage audit has an explicit design
# decision here. These are proposals, not silent runtime changes: the PDF makes the
# problem, replacement contract, expected landing band, and validation gate visible.
RETUNE_REMEDIATIONS = {
    "chain_reaction": {
        "decision": "IMPLEMENTED",
        "eta": "wk 12-16",
        "problem": "The old rule depended on every enabled split slot maturing and turning green inside one 14-day window.",
        "proposal": "Use Zyn's shared Forward Week counter and bank 10 weeks; a week needs 2 judgeable sessions and only 1 Forward Session, with no plan or split-slot model.",
        "validation": "Unplanned, edited, 2/3/4/5-day and calisthenics histories all advance through the same visible counter.",
    },
    "bounce_back": {
        "decision": "IMPLEMENTED",
        "eta": "wk 9-12",
        "problem": "The old comeback event could never progress until the user first produced a sufficiently light week.",
        "proposal": "Use Zyn's shared Forward Session counter and bank 28 sessions; exercise-relative changes are capped at +/-5% and averaged, so no setback, plan, or above-normal volume is required.",
        "validation": "Misses and program edits delay but never reset; extra sets and same-day doubles cannot accelerate the count.",
    },
    "bullseye": {
        "decision": "IMPLEMENTED",
        "eta": "wk 16-20",
        "problem": "Removing the history gate lets one precise call satisfy Silver too early and can invert Marksman -> Bullseye order.",
        "proposal": "Require one completed call plus 8 weeks since the first call; then land a second 14-day, 4-chase call within 5%.",
        "validation": "P50 must follow Marksman and precede Gold called-shot rewards.",
    },
    "clockwork": {
        "decision": "IMPLEMENTED",
        "eta": "wk 13",
        "problem": "Plan adherence, usual start time, session duration and vacation pauses made a consistency badge hard to explain and impossible for unplanned lifters.",
        "proposal": "Use Nyra's shared Rhythm counter: bank 3 fixed four-week blocks, each with at least 3 Active Weeks.",
        "validation": "A one-week miss inside each block still passes; extra sessions, workout time and planned frequency change nothing.",
    },
    "new_seam": {
        "decision": "IMPLEMENTED",
        "eta": "wk 18-21",
        "problem": "The bespoke exercise-pair trial was difficult to explain and made the scouter lane unrelated to its bronze, gold and legendary counterparts.",
        "proposal": "Use the shared Balanced Cycle counter: bank 8 fixed 14-day cycles where every enabled group gets 2+ working sets on 2 days. Misses never reset.",
        "validation": "Test 1-10 enabled groups, PPL and full-body plans, a missed cycle, and immediate disabled-group exclusion.",
    },
    "recovery_protocol": {
        "decision": "IMPLEMENTED",
        "eta": "wk 32-34",
        "problem": "Sleep import, a personal sleep baseline, plan adherence and a rolling trial made the realm inaccessible to users without reliable sleep tracking.",
        "proposal": "Use Luma's shared Recovery Week counter and bank 30 weeks; sleep remains useful recovery context, never an unlock gate.",
        "validation": "Changing plan, sleep source, load or exercises cannot alter the counter; misses delay and never reset.",
    },
    "chamber_resident": {
        "decision": "IMPLEMENTED",
        "eta": "wk 26",
        "problem": "Rewards exceeding the plan, so a disciplined lifter may never earn it and others may add junk work just for the badge.",
        "proposal": "Bank 24 Active Weeks. Each needs qualifying workouts on 2 different days; misses add nothing and erase nothing.",
        "validation": "Planned frequency and extra sessions cannot change the date; one complete week off delays by one week without resetting progress.",
    },
    "undimmed": {
        "decision": "IMPLEMENTED",
        "eta": "wk 29",
        "problem": "The baseline, holiday and deload exception run on different clocks, making the week-26 landing and failure allowance ambiguous.",
        "proposal": "Bank 7 of Nyra's fixed Rhythm Blocks; a failed block adds nothing and never removes a banked block.",
        "validation": "No volume baseline or deload exception remains; two missed weeks fail only their four-week block.",
    },
    "raised_bar": {
        "decision": "IMPLEMENTED",
        "eta": "wk 27-32",
        "problem": "A 4-week baseline with no history gate can complete near week 13 despite occupying a Gold week-30 slot.",
        "proposal": "Require 16 history weeks, freeze an 8-week baseline, set a target 10% higher, then hit 8 of the next 10 weeks.",
        "validation": "Targets cannot reset mid-window; reference P50 should land week 27-32.",
    },
    "full_spectrum": {
        "decision": "IMPLEMENTED",
        "eta": "wk 32-36",
        "problem": "Heavy/high-rep zones made users alter sound programming and made progress difficult to read.",
        "proposal": "Use Gosi's shared Complete Coverage Week counter and bank 26 weeks. Weight and rep range do not matter.",
        "validation": "Barbell, machine, lateral-raise and bodyweight-only programs advance identically when enabled-group coverage is equal.",
    },
    "true_north": {
        "decision": "IMPLEMENTED",
        "eta": "wk 29-33",
        "problem": "Frozen strength references, region receipts and shield accounting made the old scouter difficult to understand and sensitive to exercise rotation.",
        "proposal": "Reach the 4-Active-Week Bearing Check of Passage 4. An Active Week is always two qualifying days under the Passage phase.",
        "validation": "No formal workout plan, exercise roster, volume target or per-region pass is required; one calendar week can credit once.",
    },
    "unbowed": {
        "decision": "IMPLEMENTED",
        "eta": "wk 38-42",
        "problem": "The old 32-week answer-every-dip contract was difficult to explain, easy to reset, and still tied progress to an adversity event.",
        "proposal": "Use Zyn's shared Current Block counter and bank 9 fixed blocks, each passing with 3 Forward Weeks out of 4.",
        "validation": "One missed week per block is safe; failed blocks erase nothing; no workload or drawdown clause remains.",
    },
    "held_course": {
        "decision": "IMPLEMENTED",
        "eta": "wk 33-39",
        "problem": "The old contract combined a baseline gate, phase tenure, region targets and a consecutive-miss rule in one opaque ring.",
        "proposal": "Complete Passage 4 at Landfall: Bulk reaches 101% of departure Strength Trend, Maintain retains 99%, or Cut retains 95%.",
        "validation": "A miss enters Headwinds and retries every two Active Weeks; changing phase recharts only the unfinished Passage.",
    },
    "clockspire_engine": {
        "decision": "IMPLEMENTED",
        "eta": "wk 61",
        "problem": "The 4-day gap rule conflicts with four allowed off weeks, while the 12-active-week volume baseline starts later than the hold.",
        "proposal": "Bank 15 of Nyra's fixed Rhythm Blocks, using exactly the same 3-of-4 Active-Week rule as the earlier scouters.",
        "validation": "The Final Form precedes the reference landing, and no plan, volume band, gap clock or shield ledger remains.",
    },
    "phoenix": {
        "decision": "IMPLEMENTED",
        "eta": "wk 54-62",
        "problem": "Any drawdown-and-reclaim requirement can be indefinitely unavailable and makes a deliberate fall look useful.",
        "proposal": "Use Zyn's shared Forward Session counter and bank 176 sessions; the capped, exercise-relative average rewards repeated return, not manufactured loss.",
        "validation": "Flat, growing, cutting, deload and no-drawdown histories remain earnable without artificial volume.",
    },
    "singularity_witness": {
        "decision": "IMPLEMENTED",
        "eta": "dynamic / live forecast",
        "problem": "A fixed week promise ignores two independent rival climbs, three dwell floors per cycle, and the first cycle's Vego Gold rebirth gate.",
        "proposal": "Keep the true two-cycle gate. Forecast from remaining dwell, live PL gap, the fixed 0.5% rival curve, and incomplete Gold objectives.",
        "validation": "Forecast never beats minimum remaining dwell and an absent week advances neither the rival clock nor its ETA.",
    },
    "polaris": {
        "decision": "IMPLEMENTED",
        "eta": "wk 62-68",
        "problem": "Quarterly references plus dose, working-weight, strength and shield checks made the scouter harder to explain than Orin's full ladder.",
        "proposal": "Reach the 4-Active-Week Bearing Check of Passage 8, after seven complete Passages and its two-workout departure.",
        "validation": "The final form still precedes the scouter; skipped weeks pause and same-day doubles or extra sets cannot accelerate it.",
    },
    "range_warden": {
        "decision": "IMPLEMENTED",
        "eta": "mo 20-23",
        "problem": "Fourteen of 20 months lands about 21 weeks before the intended Legendary tenure position and assumes six regions.",
        "proposal": "Require 18 of 24 active months, targets across every enabled strength region, and 3 precision lands within 5%.",
        "validation": "Simulate 3-6 enabled regions and target churn; P50 should land month 20-23.",
    },
    "unified_theory": {
        "decision": "IMPLEMENTED",
        "eta": "wk 62-72",
        "problem": "Five simultaneous recovery conditions made one badge harder to explain than Luma's entire earlier ladder.",
        "proposal": "Use the shared Recovery Cycle counter and bank 8 completed cycles.",
        "validation": "Every cycle shows the same build -> user-marked 0-60% deload (including a full week off) -> return receipt; completed cycles never reset.",
    },
    "master_of_arms": {
        "decision": "IMPLEMENTED",
        "eta": "wk 72-84",
        "problem": "Four simultaneous checks made one scouter harder to explain than Gosi's whole earlier ladder.",
        "proposal": "Use the shared Complete Coverage Week counter and bank 60 weeks; misses delay and never reset it.",
        "validation": "Upper/lower, full-body, PPL and minimalist plans all show one monotone weeks-banked counter.",
    },
    "atlas_age": {
        "decision": "IMPLEMENTED",
        "eta": "wk 87",
        "problem": "The half-year comparison was opaque, could run far beyond its ETA, and punished ordinary bulk/cut changes.",
        "proposal": "Use the shared cumulative Solid Week counter: bank 80 weeks with 2+ training days and at least 80% of Usual Week sets; no consecutive requirement.",
        "validation": "Missed and low weeks add nothing but never reset; extra work cannot add more than one weekly credit.",
    },
    "marksman": {
        "decision": "PENDING",
        "eta": "wk 8-14",
        "problem": "Live code grants any completed PR target; the catalog promises a +3% call held 14 days and chased on 3 days.",
        "proposal": "Reuse Bullseye's immutable call ledger for the first call: frozen best, +3%, 14 open days, 3 chase days and verified first crossing.",
        "validation": "Reject edited, low-margin, short-hold and one-day targets; preserve clean first calls.",
    },
    "deload_discipline": {
        "decision": "IMPLEMENTED",
        "eta": "wk 14-18",
        "problem": "A trained-only back-off excludes legitimate full weeks off, while an unmarked empty week cannot prove deload intent.",
        "proposal": "Use the shared Recovery Cycle counter and require 2 completed cycles; the user marks the deload, which may be fully off or no more than 60% of baseline sets.",
        "validation": "Unmarked absence never grants; marked 0-60% deloads do, and set count—not lifted weight or exercise choice—defines trained weeks.",
    },
    "perfect_form": {
        "decision": "IMPLEMENTED",
        "eta": "wk 17-20",
        "problem": "The old one-session evaluator and proposed fixed-roster replacement were both mismatched to a durable realm unlock.",
        "proposal": "Use Gosi's shared Coverage Block counter and bank 4 fixed blocks, each passing with 3 Complete Coverage Weeks out of 4.",
        "validation": "One good session cannot grant; program changes do not reset progress; failed blocks add nothing and erase nothing.",
    },
    "scanner_breaker": {
        "decision": "PENDING",
        "eta": "wk 20-28",
        "problem": "Live threshold is 9,000 after 8 weeks; the current catalog and forecast place the milestone at 11,500.",
        "proposal": "Set 11,500 live, keep history as a separate chip, and forecast from the user's measured PL pace.",
        "validation": "Replay opening-ramp and mature histories; no grant below 11,501 and no folded gate.",
    },
    "serial_achiever": {
        "decision": "PENDING",
        "eta": "mo 6-10",
        "problem": "Live code counts any 10 goals, allowing a batch of easy frequency goals to farm Gold.",
        "proposal": "Count 10 qualifying called shots across >=4 exercises. Every valid call counts; use the larger threshold instead of a monthly cap.",
        "validation": "Frequency goals contribute zero, every legitimate call remains visible, and the Gold landing still follows both Silver rewards.",
    },
    "rested_edge": {
        "decision": "IMPLEMENTED",
        "eta": "wk 51-55",
        "problem": "Rested PR coverage depended on split shape, while the proposed plan-and-cycle compound was still too complex.",
        "proposal": "Keep the legacy key, display Equilibrium, and award it at 96 Rested Workouts.",
        "validation": "No PR, plan, muscle or exercise dependency remains; the visible counter is monotone and never resets.",
    },
    "bottomless": {
        "decision": "IMPLEMENTED",
        "eta": "wk 50-58",
        "problem": "PR and per-exercise depth requirements excluded stable accessory work and produced a cumbersome multi-column receipt.",
        "proposal": "Use the shared Arsenal Mark counter and earn 600 marks; each mark needs 2+ effective sets on the same exercise on 2 distinct qualifying days.",
        "validation": "Bodyweight and isolation work qualify without PRs; one-offs, same-day extras and non-qualifying micro-sessions earn zero.",
    },
    "called_shot": {
        "decision": "PENDING",
        "eta": "mo 11-14",
        "problem": "Live code omits the promised margin, hold, chase, enabled-scope coverage and edit-reset receipts.",
        "proposal": "Require 6 immutable calls at +5%, held 21 days and chased on 6 days, covering min(5, enabled regions).",
        "validation": "Every counted call must carry all receipts; changing enabled scope cannot retroactively grant.",
    },
    "unbroken_year": {
        "decision": "IMPLEMENTED",
        "eta": "wk 85 / mo 19.6",
        "problem": "Live Eternal Flame awards at 26 shielded weeks, earlier than several Gold contracts and far below the 84-week promise.",
        "proposal": "Complete 72 Active Weeks inside any rolling 84-week window. The 12 spare weeks replace every shield and reset rule.",
        "validation": "Exact 72-of-84 histories pass; the realm follows the Final Form and prismatic scouter for the reference lifter.",
    },
    "peak_week": {
        "decision": "IMPLEMENTED",
        "eta": "wk 13",
        "problem": "The old 15-25% spike was too steep and encouraged peaking instead of sustainable improvement.",
        "proposal": "After 6 trained weeks, reach 105% work per set across established exercises while completing at least 80% of the usual set budget.",
        "validation": "New/heavier exercise substitutions and added sets cannot raise the score; same-roster load or rep progress passes.",
    },
    "atlas_month": {
        "decision": "IMPLEMENTED",
        "eta": "wk 68",
        "problem": "Live code opens at 16 weeks and beats a moving record; catalog requires 48 weeks and +5% over a frozen best.",
        "proposal": "At 48 logged weeks, freeze the best established-exercise 28-day work-per-set benchmark; beat it by 5% with at least 80% of its sets and no upper-volume penalty.",
        "validation": "No gate-open grant, exercise-switch inflation, one-set cherry-pick or high-rep exploit; extra legitimate work never disqualifies.",
    },
    "second_wind": {
        "decision": "IMPLEMENTED",
        "eta": "wk 23-27",
        "problem": "The old rule required a 5% Power Level drop before progress could even begin, then exposed a rounding-sensitive reclaim.",
        "proposal": "Use Zyn's shared Forward Session counter and bank 72 sessions; the capped, exercise-relative average needs no dip, peak, or hidden recovery state.",
        "validation": "Extra sets, new exercises and same-day doubles cannot accelerate credit; ordinary stable training stays eligible.",
    },
}

# Stable decision-record order. Entries 1-21 preserve the user's numbered audit;
# entries 22-33 are the newly flagged next-review queue.
REMEDIATION_ORDER = [
    "bounce_back", "recovery_protocol", "chamber_resident", "phoenix",
    "singularity_witness", "chain_reaction", "bullseye", "clockwork",
    "new_seam", "undimmed", "raised_bar", "full_spectrum", "true_north",
    "unbowed", "held_course", "clockspire_engine", "polaris", "range_warden",
    "unified_theory", "master_of_arms", "atlas_age",
    "marksman", "deload_discipline", "perfect_form", "scanner_breaker",
    "serial_achiever", "rested_edge", "bottomless", "called_shot",
    "unbroken_year", "peak_week", "atlas_month", "second_wind",
]

FREE_REALMS = [
    ("Nebula Void", ASSETS / "TimeChamberHero.imageset" / "timechamber_hero.png", True),
    ("White Void", ASSETS / "ChamberWhite.imageset" / "bg_white.png", False),
    ("Volcanic Forge", ASSETS / "ChamberVolcanic.imageset" / "bg_volcanic.png", False),
    ("Storm Realm", ASSETS / "ChamberStorm.imageset" / "bg_storm.png", False),
    ("Aurora Tundra", ASSETS / "ChamberAurora.imageset" / "bg_aurora.png", False),
]

JOURNEY_REALMS = [
    ("Verdant Ruin", ASSETS / "Realm_verdant.imageset" / "art.png", "Meet your weekly streak target", "wk 1-2"),
    ("Frostforge", ASSETS / "Realm_frostforge.imageset" / "art.png", "PL 2,000", "wk 1-2"),
    ("Dust Barrens", ASSETS / "Realm_barrens.imageset" / "art.png", "10 workouts", "wk 3"),
    ("The Abyss", ASSETS / "Realm_abyss.imageset" / "art.png", "PL 5,000", "wk 2-mo 2"),
    ("Golden Sanctuary", ASSETS / "ChamberSanctuary.imageset" / "bg_sanctuary.png", "PL 9,000", "~mo 3"),
    ("Obsidian Sanctum", ASSETS / "Realm_obsidian.imageset" / "art.png", "Beat Vexeth cycle 1", "mo 4-6"),
]

SPECIAL_REALMS = [
    ("Shattered Chamber", ASSETS / "Realm_shattered_chamber.imageset" / "art.png", "Storm Unbound - 176 Forward Sessions", "~mo 13"),
    ("Crimson Court", ASSETS / "Realm_crimson_court.imageset" / "art.png", "Vexeth cycle 2", "mo 8-12"),
    ("High Orbit", ASSETS / "Realm_high_orbit.imageset" / "art.png", "ZENITH - PL 15,000", "mo 6-12"),
    ("Year One", ASSETS / "Realm_year_one.imageset" / "art.png", "365 days after first scan", "day 365"),
]


def clean(text: str) -> str:
    replacements = {
        "—": "-", "–": "-", "‑": "-", "−": "-", "→": "->",
        "“": '"', "”": '"', "‘": "'", "’": "'", "×": "x",
        "≥": ">=", "≤": "<=", "·": "/", "…": "...", "⚠": "",
    }
    for old, new in replacements.items():
        text = text.replace(old, new)
    text = re.sub(r"\*\*|`|\*", "", text)
    text = unicodedata.normalize("NFKC", text)
    return re.sub(r"\s+", " ", text).strip()


def slug_name(name: str) -> str:
    return clean(name).lower().replace("-", " ").replace("the ", "").strip()


def parse_badge_keys() -> dict[str, str]:
    out: dict[str, str] = {}
    pattern = re.compile(r"\*\*(.*?)\*\* `([^`]+)`")
    for line in CATALOG.read_text().splitlines():
        if not line.startswith("| "):
            continue
        match = pattern.search(line)
        if match:
            out[slug_name(match.group(1))] = match.group(2)
    return out


def parse_chart() -> list[dict]:
    key_by_name = parse_badge_keys()
    rows = []
    for line in CHART.read_text().splitlines():
        if not line.startswith("| ") or line.startswith("| wk") or line.startswith("|---"):
            continue
        cols = [part.strip() for part in line.strip().strip("|").split("|")]
        if len(cols) != 7:
            continue
        week_raw, badge_raw, patron, tier, criterion, reward, look = cols
        badge = clean(badge_raw)
        match = re.search(r"\d+", week_raw)
        if not match:
            continue
        row = {
            "week": int(match.group()),
            "flagged": "⚠" in week_raw,
            "badge": badge,
            "key": key_by_name.get(slug_name(badge)),
            "patron": clean(patron),
            "tier": clean(tier).lower(),
            "criterion": clean(criterion),
            "reward": clean(reward),
            "look": clean(look),
        }
        rows.append(row)
    if len(rows) != 96:
        raise RuntimeError(f"Expected 96 roadmap rows, found {len(rows)}")
    missing_keys = [row["badge"] for row in rows if not row["key"]]
    if missing_keys:
        raise RuntimeError(f"Missing badge keys: {missing_keys}")
    return rows


def parse_catalog_confidence() -> dict[str, str]:
    """Read the catalog's explicit ETA-confidence grade for all 96 badges."""
    result: dict[str, str] = {}
    pattern = re.compile(r"\*\*(.*?)\*\* `([^`]+)`")
    for line in CATALOG.read_text().splitlines():
        if not line.startswith("| ") or line.startswith("| wk") or line.startswith("|---"):
            continue
        cols = [part.strip() for part in line.strip().strip("|").split("|")]
        if len(cols) != 9:
            continue
        match = pattern.search(cols[2])
        if match:
            result[match.group(2)] = clean(cols[8]).lower()
    if len(result) != 96:
        raise RuntimeError(f"Expected 96 catalog confidence rows, found {len(result)}")
    return result


def progress_complexity(row: dict) -> str:
    """UI cost of showing honest progress toward one criterion."""
    text = f" {row['criterion'].lower()} "
    compound_markers = (
        " and ", " plus ", " both ", " every ", " including ", " while ",
        "four things", "all three", "without ever", "then ",
    )
    rolling_markers = (
        "week", "month", "quarter", "year", "within", "straight", "running",
        "streak", "last ", "back-to-back", "window", "days",
    )
    if any(marker in text for marker in compound_markers):
        return "COMPOUND"
    if any(marker in text for marker in rolling_markers):
        return "ROLLING"
    return "SIMPLE"


def audit_disposition(row: dict, confidence: str) -> str:
    remediation = RETUNE_REMEDIATIONS.get(row["key"])
    if remediation and remediation.get("decision", "PENDING") == "IMPLEMENTED":
        return "REPAIRED"
    if row["flagged"] or confidence == "low":
        return "ATTENTION"
    if confidence == "medium":
        return "WATCH"
    return "PASS"


def enrich_audit(rows: list[dict]) -> list[dict]:
    confidence = parse_catalog_confidence()
    live_keys = set(json.loads(CONFIG.read_text())["badges"])
    nyra_presence = {"ignition", "steady_flame", "chamber_resident", "kept_year"}
    nyra_rhythm = {"even_burn", "clockwork", "undimmed", "clockspire_engine"}
    nyra_reliability = {"pilot_light", "long_vigil", "unbroken_cadence", "unbroken_year"}
    nyra_simplified = nyra_presence | nyra_rhythm | nyra_reliability
    gosi_arsenal = {"explorer", "many_angles", "full_arsenal", "bottomless"}
    gosi_coverage = {"full_circle", "no_weak_link", "full_spectrum", "master_of_arms"}
    gosi_blocks = {"well_tended", "perfect_form", "no_cold_corners", "wellspring_eternal"}
    gosi_simplified = gosi_arsenal | gosi_coverage | gosi_blocks
    zyn_sessions = {"momentum", "bounce_back", "second_wind", "phoenix"}
    zyn_weeks = {"quiet_answer", "chain_reaction", "hidden_reserve", "still_thunder"}
    zyn_blocks = {"live_current", "undercurrent", "unbowed", "greencrown"}
    zyn_simplified = zyn_sessions | zyn_weeks | zyn_blocks
    orin_departures = {"baseline", "trim_the_sails", "cross_bearing", "master_of_seasons"}
    orin_bearings = {"first_bearing", "steady_hand", "true_north", "polaris"}
    orin_landfalls = {"first_watch", "set_the_course", "held_course", "great_circle"}
    orin_simplified = orin_departures | orin_bearings | orin_landfalls
    enriched = []
    for source in rows:
        row = dict(source)
        # The catalog's older confidence grades describe Nyra's superseded plan,
        # volume, shield, and timing contracts. Her live three-counter ladder has
        # deterministic reference pacing and no longer inherits those warnings.
        row["confidence"] = "high" if row["key"] in nyra_simplified | gosi_simplified | zyn_simplified | orin_simplified else confidence[row["key"]]
        row["runtime"] = "LIVE" if row["key"] in live_keys else "STAGED"
        if row["key"] in nyra_presence | gosi_arsenal | gosi_coverage | zyn_sessions | zyn_weeks | orin_departures:
            row["complexity"] = "SIMPLE"
        elif row["key"] in nyra_rhythm | nyra_reliability | gosi_blocks | zyn_blocks | orin_bearings:
            row["complexity"] = "ROLLING"
        elif row["key"] in orin_landfalls:
            row["complexity"] = "COMPOUND"
        else:
            row["complexity"] = progress_complexity(row)
        row["disposition"] = audit_disposition(row, row["confidence"])
        enriched.append(row)
    return enriched


def find_single(folder: Path, preferred: str | None = None) -> Path:
    if preferred and (folder / preferred).exists():
        return folder / preferred
    files = sorted(folder.glob("*.png"))
    if len(files) != 1:
        raise RuntimeError(f"Expected one PNG in {folder}, found {len(files)}")
    return files[0]


def character_asset(key: str, stage: int) -> Path:
    cap = key.capitalize()
    if stage == 0:
        folder = ASSETS / f"Character{cap}.imageset"
        preferred = f"character-{key}.png" if key != "orin" else "art.png"
    elif stage == 1:
        folder, preferred = ASSETS / f"Character{cap}Form2.imageset", "art.png"
    elif stage == 2:
        folder, preferred = ASSETS / f"Character{cap}Form3.imageset", "art.png"
    else:
        folder, preferred = ASSETS / f"Character{cap}FormFinal.imageset", "art.png"
    return find_single(folder, preferred)


def realm_asset(key: str, state: str) -> Path:
    return find_single(ASSETS / f"Realm_{key}_{state.lower()}.imageset", "art.png")


def scanner_asset(key: str) -> Path:
    cap = key.capitalize()
    return find_single(ASSETS / f"ScannerChassis{cap}.imageset", "art.png")


def badge_asset(key: str) -> Path:
    return find_single(ASSETS / f"Badge_{key}.imageset", "art.png")


def player_form_asset(key: str) -> Path:
    return find_single(ASSETS / f"Form_{key}.imageset", "art.png")


def zenith_rank_asset(rank: int) -> Path:
    """Return a cached Zenith variant with one detachable prong per rank."""
    source = player_form_asset("zenith")
    target = TMP / f"zenith-rank-{rank}-{digest(file_version(source), rank)}.png"
    if not target.exists():
        render_zenith_rank(source, rank, target)
    return target


def digest(*parts: object) -> str:
    return hashlib.sha1("|".join(map(str, parts)).encode()).hexdigest()[:12]


def file_version(path: Path) -> str:
    """Return a cheap cache key that changes whenever a source asset is replaced."""
    stat = path.stat()
    return f"{stat.st_mtime_ns}:{stat.st_size}"


def crop_asset(path: Path, width: int, height: int, *, position=(0.5, 0.5), darken=0.0) -> Path:
    target = TMP / f"crop-{path.stem}-{digest(path, file_version(path), width, height, position, darken)}.jpg"
    if target.exists():
        return target
    with Image.open(path) as source:
        image = source.convert("RGB")
        image = ImageOps.fit(image, (width, height), method=Image.Resampling.LANCZOS, centering=position)
        if darken:
            overlay = Image.new("RGB", image.size, (3, 7, 14))
            image = Image.blend(image, overlay, darken)
        image.save(target, quality=90, optimize=True)
    return target


def orin_scanner_asset() -> Path:
    """Raster counterpart of the app's code-native compass-dial chassis."""
    target = TMP / "scanner-orin-compass-dial.png"
    if target.exists():
        return target

    width, height = 1032, 708
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)

    def point(x: float, y: float) -> tuple[float, float]:
        return x * width, y * height

    def cubic(start, control1, control2, end, steps=40):
        points = []
        for index in range(steps + 1):
            t = index / steps
            inverse = 1 - t
            points.append((
                inverse ** 3 * start[0]
                + 3 * inverse ** 2 * t * control1[0]
                + 3 * inverse * t ** 2 * control2[0]
                + t ** 3 * end[0],
                inverse ** 3 * start[1]
                + 3 * inverse ** 2 * t * control1[1]
                + 3 * inverse * t ** 2 * control2[1]
                + t ** 3 * end[1],
            ))
        return points

    anchors = [
        (point(0.015, 0.50), point(0.03, 0.24), point(0.09, 0.09), point(0.20, 0.08)),
        (point(0.20, 0.08), point(0.36, 0.015), point(0.64, 0.015), point(0.80, 0.08)),
        (point(0.80, 0.08), point(0.91, 0.09), point(0.97, 0.24), point(0.985, 0.50)),
        (point(0.985, 0.50), point(0.97, 0.76), point(0.91, 0.91), point(0.80, 0.92)),
        (point(0.80, 0.92), point(0.64, 0.985), point(0.36, 0.985), point(0.20, 0.92)),
        (point(0.20, 0.92), point(0.09, 0.91), point(0.03, 0.76), point(0.015, 0.50)),
    ]
    outline = []
    for segment in anchors:
        points = cubic(*segment)
        outline.extend(points if not outline else points[1:])

    bright = (232, 238, 244, 255)
    detail = (184, 200, 214, 255)
    draw.line(outline, fill=bright, width=16, joint="curve")
    draw.ellipse((width * 0.055, height * 0.10,
                  width * 0.945, height * 0.90),
                 outline=detail, width=8)

    details = [
        ((0.50, 0.025), (0.50, 0.14)), ((0.50, 0.86), (0.50, 0.975)),
        ((0.015, 0.50), (0.13, 0.50)), ((0.87, 0.50), (0.985, 0.50)),
        ((0.18, 0.18), (0.28, 0.28)), ((0.82, 0.18), (0.72, 0.28)),
        ((0.18, 0.82), (0.28, 0.72)), ((0.82, 0.82), (0.72, 0.72)),
    ]
    for start, end in details:
        draw.line((point(*start), point(*end)), fill=detail, width=9)

    # Four cardinal fasteners preserve the industrial feel of the other chassis.
    for x, y in [(0.50, 0.08), (0.92, 0.50), (0.50, 0.92), (0.08, 0.50)]:
        cx, cy = point(x, y)
        radius = 12
        draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius),
                     fill=(28, 36, 46, 255), outline=bright, width=5)

    image.save(target, optimize=True)
    return target


def scanner_variant(key: str, tier: str) -> Path:
    source_path = orin_scanner_asset() if key == "orin" else scanner_asset(key)
    target = TMP / f"scanner-{key}-{tier}-{digest(source_path, file_version(source_path))}.png"
    if target.exists():
        return target
    with Image.open(source_path) as source:
        rgba = source.convert("RGBA")
        alpha = rgba.getchannel("A")
        gray = ImageOps.grayscale(rgba.convert("RGB"))
        gray = ImageEnhance.Contrast(gray).enhance(1.22)
        if tier == "bronze":
            rgb = ImageOps.colorize(gray, "#11151B", "#9B7458")
        elif tier == "silver":
            rgb = ImageOps.colorize(gray, "#111824", "#D7E7F4")
        elif tier == "gold":
            rgb = ImageOps.colorize(gray, "#2B1604", "#FFD34D")
        else:
            base = ImageOps.colorize(gray, "#101725", "#E4F8FF")
            gradient = Image.new("RGB", rgba.size)
            draw = ImageDraw.Draw(gradient)
            spectrum = ["#64D2FF", "#9D8CFF", "#F5A623", "#63E0C8", "#B8FAFF"]
            for x in range(rgba.width):
                span = (rgba.width - 1) / (len(spectrum) - 1)
                idx = min(len(spectrum) - 2, int(x / span))
                local = (x - idx * span) / span
                a = tuple(int(spectrum[idx][i:i+2], 16) for i in (1, 3, 5))
                b = tuple(int(spectrum[idx + 1][i:i+2], 16) for i in (1, 3, 5))
                col = tuple(round(a[j] * (1 - local) + b[j] * local) for j in range(3))
                draw.line((x, 0, x, rgba.height), fill=col)
            lit = ImageChops.multiply(gradient, Image.merge("RGB", (gray, gray, gray)))
            rgb = Image.blend(base, lit, 0.45)
        out = rgb.convert("RGBA")
        out.putalpha(alpha)
        out.save(target, optimize=True)
    return target


def register_fonts() -> None:
    fonts = {
        "SF": "/System/Library/Fonts/SFNS.ttf",
        "SFRounded": "/System/Library/Fonts/SFNSRounded.ttf",
        "Mono": "/System/Library/Fonts/SFNSMono.ttf",
        "DIN": "/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf",
    }
    for name, path in fonts.items():
        pdfmetrics.registerFont(TTFont(name, path))


def text_width(text: str, font: str, size: float) -> float:
    return pdfmetrics.stringWidth(text, font, size)


def wrap_lines(text: str, font: str, size: float, width: float, max_lines: int | None = None) -> list[str]:
    words = clean(text).split()
    lines: list[str] = []
    current = ""
    while words:
        word = words.pop(0)
        candidate = f"{current} {word}".strip()
        if not current or text_width(candidate, font, size) <= width:
            current = candidate
            continue
        lines.append(current)
        current = word
        if max_lines and len(lines) == max_lines - 1:
            rest = " ".join([current] + words)
            while rest and text_width(rest + "...", font, size) > width:
                rest = rest.rsplit(" ", 1)[0] if " " in rest else rest[:-1]
            lines.append(rest + ("..." if words else ""))
            return lines
    if current:
        lines.append(current)
    return lines[:max_lines] if max_lines else lines


def draw_text(c: canvas.Canvas, text: str, x: float, y: float, width: float,
              font="SF", size=10, leading=None, color=INK, max_lines=None) -> float:
    leading = leading or size * 1.25
    c.setFont(font, size)
    c.setFillColor(color)
    for line in wrap_lines(text, font, size, width, max_lines):
        c.drawString(x, y, line)
        y -= leading
    return y


def rounded_panel(c: canvas.Canvas, x: float, y: float, w: float, h: float,
                  fill=CARD, stroke=LINE, radius=14, alpha=0.96) -> None:
    c.saveState()
    c.setFillColor(fill)
    c.setFillAlpha(alpha)
    c.setStrokeColor(stroke)
    c.setStrokeAlpha(0.9)
    c.setLineWidth(0.8)
    c.roundRect(x, y, w, h, radius, fill=1, stroke=1)
    c.restoreState()


def draw_fill_image(c: canvas.Canvas, path: Path, x: float, y: float, w: float, h: float,
                    *, position=(0.5, 0.5), darken=0.0, quality=2) -> None:
    crop = crop_asset(path, max(2, round(w * quality)), max(2, round(h * quality)),
                      position=position, darken=darken)
    c.drawImage(str(crop), x, y, width=w, height=h, mask="auto")


def draw_contain_image(c: canvas.Canvas, path: Path, x: float, y: float, w: float, h: float) -> None:
    with Image.open(path) as image:
        iw, ih = image.size
    scale = min(w / iw, h / ih)
    dw, dh = iw * scale, ih * scale
    c.drawImage(str(path), x + (w - dw) / 2, y + (h - dh) / 2,
                width=dw, height=dh, mask="auto")


def overlay(c: canvas.Canvas, alpha=0.7, color=VOID) -> None:
    c.saveState()
    c.setFillColor(color)
    c.setFillAlpha(alpha)
    c.rect(0, 0, PAGE_W, PAGE_H, fill=1, stroke=0)
    c.restoreState()


def full_background(c: canvas.Canvas, path: Path, darken=0.72, position=(0.5, 0.5)) -> None:
    draw_fill_image(c, path, 0, 0, PAGE_W, PAGE_H, position=position, darken=0.0, quality=3)
    overlay(c, darken)


def eyebrow(c: canvas.Canvas, text: str, x: float, y: float, color=CYAN, size=8) -> None:
    c.setFont("Mono", size)
    c.setFillColor(color)
    c.drawString(x, y, clean(text).upper())


def page_header(c: canvas.Canvas, kicker: str, title: str, subtitle: str = "", accent=CYAN) -> None:
    eyebrow(c, kicker, MARGIN, PAGE_H - 34, accent, 7.5)
    c.setFont("DIN", 29)
    c.setFillColor(INK)
    c.drawString(MARGIN, PAGE_H - 68, clean(title).upper())
    if subtitle:
        draw_text(c, subtitle, MARGIN, PAGE_H - 88, PAGE_W - 2 * MARGIN,
                  font="SF", size=9.2, leading=11.5, color=MUTED, max_lines=2)
    c.setStrokeColor(accent)
    c.setStrokeAlpha(0.5)
    c.setLineWidth(1.2)
    c.line(MARGIN, PAGE_H - 104, PAGE_W - MARGIN, PAGE_H - 104)


def footer(c: canvas.Canvas, page_no: int, label: str = "SETT / V5.1 UNLOCK ROADMAP") -> None:
    c.setStrokeColor(LINE)
    c.setStrokeAlpha(0.8)
    c.line(MARGIN, 24, PAGE_W - MARGIN, 24)
    c.setFillColor(MUTED)
    c.setFont("Mono", 6.4)
    c.drawString(MARGIN, 12, label)
    c.drawRightString(PAGE_W - MARGIN, 12, f"{page_no:02d}")


def eta_label(week: int) -> str:
    if week <= 8:
        return f"~WK {week}"
    if week < 52:
        return f"~WK {week} / {week / 4.345:.1f} MO"
    return f"~WK {week} / {week / 52:.1f} YR"


def reward_kind(row: dict) -> str:
    reward = row["reward"].upper()
    if "FORM" in reward:
        return "form"
    if "SCOUTER" in reward:
        return "scouter"
    return "realm"


def form_stage(row: dict) -> int:
    reward = row["reward"].upper()
    if "FINAL" in reward:
        return 3
    if "FORM III" in reward:
        return 2
    if "FORM II" in reward:
        return 1
    return 0


def form_name(row: dict) -> str:
    quoted = re.search(r'"([^"]+)"', row["reward"])
    return quoted.group(1) if quoted else row["reward"]


def realm_state(row: dict) -> str:
    for state in ["THRESHOLD", "STIRRED", "SOVEREIGN", "ASCENDED"]:
        if state in row["reward"].upper():
            return state.lower()
    raise RuntimeError(f"No realm state in {row['reward']}")


def draw_cover(c: canvas.Canvas) -> None:
    bg = ASSETS / "TimeChamberHero.imageset" / "timechamber_hero.png"
    draw_fill_image(c, bg, 0, 0, PAGE_W, PAGE_H, position=(0.5, 0.46), darken=0.16, quality=3)
    c.saveState()
    c.setFillColor(VOID)
    c.setFillAlpha(0.60)
    c.rect(0, 0, PAGE_W, PAGE_H, fill=1, stroke=0)
    c.restoreState()

    # Scanner-bracket corners.
    c.setStrokeColor(CYAN)
    c.setStrokeAlpha(0.7)
    c.setLineWidth(1.2)
    for x, sx in [(22, 1), (PAGE_W - 22, -1)]:
        c.line(x, PAGE_H - 38, x + sx * 42, PAGE_H - 38)
        c.line(x, PAGE_H - 38, x, PAGE_H - 80)
        c.line(x, 38, x + sx * 42, 38)
        c.line(x, 38, x, 80)

    eyebrow(c, "Sett complete progression guide / 2026", 36, PAGE_H - 84, CYAN_CORE, 8)
    c.setFont("DIN", 50)
    c.setFillColor(INK)
    c.drawString(36, PAGE_H - 144, "THE COMPLETE")
    c.setFillColor(GOLD_PALE)
    c.drawString(36, PAGE_H - 197, "SETT GUIDE")
    draw_text(c, "How progression works - then every patron, badge, form, scouter, and realm.",
              38, PAGE_H - 228, 420, font="SFRounded", size=13, leading=16, color=CYAN_CORE)

    rounded_panel(c, 36, PAGE_H - 334, 468, 72, fill=VOID, stroke=CYAN, radius=14, alpha=0.84)
    c.setFont("DIN", 20)
    c.setFillColor(INK)
    c.drawString(52, PAGE_H - 294,
                 "8 PATRONS / 96 BADGES / 32 FORMS / 32 DOMAIN REALMS")
    c.setFont("Mono", 7.3)
    c.setFillColor(MUTED)
    c.drawString(52, PAGE_H - 314, "REFERENCE PACE: INTERMEDIATE / 4 DAYS PER WEEK / ONE MISSED WEEK PER 12")

    # Eight actual final-form portraits.
    tile_w, tile_h, gap = 106, 106, 8
    start_x = (PAGE_W - (4 * tile_w + 3 * gap)) / 2
    for idx, patron in enumerate(PATRONS):
        row, col = divmod(idx, 4)
        x = start_x + col * (tile_w + gap)
        y = 190 - row * (tile_h + 10)
        rounded_panel(c, x, y, tile_w, tile_h, fill=CARD, stroke=GOLD if row else CYAN, radius=12, alpha=0.92)
        draw_fill_image(c, character_asset(patron["key"], 3), x + 3, y + 3, tile_w - 6, tile_h - 6,
                        position=(0.5, 0.46), darken=0.0, quality=2)

    c.setFont("Mono", 7)
    c.setFillColor(MUTED)
    c.drawCentredString(PAGE_W / 2, 54, "CATALOG V5.1 / PHONE GUIDE")


def draw_start_here_page(c: canvas.Canvas) -> None:
    bg = ASSETS / "Realm_year_one.imageset" / "art.png"
    full_background(c, bg, darken=0.86, position=(0.50, 0.48))
    page_header(c, "Read this first", "HOW SETT PROGRESSION FITS TOGETHER",
                "Four tracks progress beside one another. Each has its own unlock rule and reward.",
                accent=CYAN)

    tracks = [
        ("PLAYER FORMS", player_form_asset("radiant"), "POWER LEVEL",
         "Base, Kindled, Ascendant, Radiant, and the endless Zenith ladder are unlocked by exact Power-Level thresholds.", CYAN, False),
        ("VEXETH", ASSETS / "CharacterVexethForm2.imageset" / "character-vexeth-form-2.png", "RELATIVE RACE",
         "Vexeth grows on his own clock. Beat his current Power Level after its dwell and training-day floors to reveal the next form.", RED, False),
        ("PATRON REWARDS", badge_asset("ignition"), "BADGES",
         "Each patron has 12 badges. Every tier pays a form first, a scouter second, and that patron's realm state third.", GOLD, False),
        ("REALMS", JOURNEY_REALMS[4][1], "MILESTONES",
         "Five realms are free. Journey and special realms use shared milestones; domain realms come from patron badges.", GREEN, True),
    ]
    card_w, card_h, gap_x, gap_y = 240, 184, 12, 12
    top = 824
    for idx, (title, icon, unlock, body, color, is_fill) in enumerate(tracks):
        row, col = divmod(idx, 2)
        x = 24 + col * (card_w + gap_x)
        y = top - (row + 1) * card_h - row * gap_y
        rounded_panel(c, x, y, card_w, card_h, fill=CARD, stroke=color, radius=14)
        if is_fill:
            draw_fill_image(c, icon, x + 12, y + 82, 82, 88, position=(0.5, 0.52), darken=0.05, quality=2)
        else:
            draw_contain_image(c, icon, x + 12, y + 82, 82, 88)
        c.setFont("DIN", 15)
        c.setFillColor(color)
        c.drawString(x + 104, y + 145, title)
        c.setFont("Mono", 6.2)
        c.setFillColor(CYAN_CORE)
        c.drawString(x + 104, y + 125, f"UNLOCKED BY / {unlock}")
        draw_text(c, body, x + 14, y + 64, card_w - 28, font="SF", size=8.0,
                  leading=10.1, color=INK, max_lines=6)

    rounded_panel(c, 24, 72, 492, 344, fill=VOID, stroke=GOLD, radius=15, alpha=0.94)
    eyebrow(c, "Guide map", 38, 390, GOLD_PALE, 7)
    c.setFont("DIN", 16)
    c.setFillColor(INK)
    c.drawString(38, 364, "LEARN THE SYSTEM, THEN ENTER EACH CHARACTER CHAPTER")
    sections_left = [
        ("DAY ZERO", "3"),
        ("BADGE REWARD LADDER", "4"),
        ("WHAT COUNTS", "5"),
        ("POWER LEVEL", "6"),
        ("PLAYER FORMS + VEXETH", "7-8"),
        ("REALM MAP", "9-11"),
        ("PATRON MAP", "12-13"),
    ]
    sections_right = [
        ("VEGO", "14-18"),
        ("BAROK", "19-23"),
        ("NYRA VOSS", "24-28"),
        ("TORREN VEX", "29-33"),
        ("LUMA Q.", "34-38"),
        ("GOSI", "39-43"),
        ("ZYN", "44-48"),
        ("ORIN", "49-54"),
    ]
    for col, items in enumerate((sections_left, sections_right)):
        x = 38 + col * 244
        c.setFont("Mono", 6.2)
        c.setFillColor(CYAN if col == 0 else GOLD_PALE)
        c.drawString(x, 338, "SYSTEM GUIDE" if col == 0 else "CHARACTER CHAPTERS")
        y = 312
        for label, page in items:
            c.setFont("DIN", 10.5)
            c.setFillColor(INK)
            c.drawString(x, y, label)
            c.setFont("Mono", 7)
            c.setFillColor(MUTED)
            c.drawRightString(x + 214, y, page)
            c.setStrokeColor(LINE)
            c.setStrokeAlpha(0.55)
            c.line(x, y - 6, x + 214, y - 6)
            y -= 29
    c.setFont("Mono", 6.1)
    c.setFillColor(MUTED)
    c.drawString(38, 92, "REFERENCE ETA: INTERMEDIATE / 4 DAYS PER WEEK / ONE MISSED WEEK PER 12 / ZERO IMPORTED HISTORY")


def draw_counting_rules_page(c: canvas.Canvas) -> None:
    bg = realm_asset("nyra", "threshold")
    full_background(c, bg, darken=0.90, position=(0.52, 0.48))
    page_header(c, "Core definitions", "WHAT COUNTS - IN PLAIN LANGUAGE",
                "These definitions repeat across the guide. A badge card overrides them only when it says so.",
                accent=GREEN)

    definitions = [
        ("VALID WORKING SET", "Not a warm-up; 1-100 reps; and, once the exercise has a verified history, at least 40% of its best estimated max. All valid sets can help a workout reach eight."),
        ("QUALIFYING WORKOUT", "At least 25 active minutes and 8 valid working sets. Paused time is removed. Tiny check-ins cannot advance workout, day, week, or block counters."),
        ("DAY + ACTIVE WEEK", "Only the first qualifying workout on a local day supplies day-based credit. Where a badge asks for an Active Week, train qualifying workouts on 2 different days."),
        ("ENABLED SCOPE", "All group or region requirements mean only what the user enables, and fixed counts cap to that set. Disabled body parts do not lower the requirement unfairly."),
        ("ESTABLISHED + VERIFIED", "An established exercise has prior qualifying-day evidence. A verified best is your own confirmed same-exercise high; an implausible jump waits for a later-day confirmation."),
        ("CALLS, BANKS + BLOCKS", "A call is a target declared against a frozen prior best. Banked credit never resets. A block is a fixed pass/fail period. A rolling window can move as weeks enter and leave."),
    ]
    card_w, card_h, gap_x, gap_y = 240, 160, 12, 10
    top = 824
    for idx, (title, body) in enumerate(definitions):
        row, col = divmod(idx, 2)
        x = 24 + col * (card_w + gap_x)
        y = top - (row + 1) * card_h - row * gap_y
        rounded_panel(c, x, y, card_w, card_h, fill=CARD, stroke=GREEN if idx < 3 else CYAN, radius=13)
        c.setFont("DIN", 14)
        c.setFillColor(GREEN if idx < 3 else CYAN_CORE)
        c.drawString(x + 14, y + 128, title)
        draw_text(c, body, x + 14, y + 104, card_w - 28, font="SF", size=8.2,
                  leading=10.4, color=INK, max_lines=8)

    rounded_panel(c, 24, 68, 492, 224, fill=VOID, stroke=GOLD, radius=14, alpha=0.95)
    eyebrow(c, "Farm defense that stays out of your way", 38, 264, GOLD_PALE, 7)
    rules = [
        "Same-day doubles collapse to one day wherever a date counter is used.",
        "Extra sets can improve real training, but cannot create extra weekly or block credits.",
        "Like-for-like metrics compare an exercise only with itself; new substitutions begin neutral.",
        "Missed periods usually pause cumulative progress. Rolling windows disclose when old weeks leave.",
        "Coverage uses enabled groups. Short anti-toggle grace periods prevent disabling a weak area for an instant award.",
    ]
    y = 234
    for rule in rules:
        c.setFillColor(GOLD_PALE)
        c.circle(40, y + 2, 2, fill=1, stroke=0)
        y = draw_text(c, rule, 50, y + 6, 446, font="SF", size=8.1,
                      leading=10.2, color=INK, max_lines=2) - 9


def draw_patron_compass_page(c: canvas.Canvas, patrons: list[dict], part: int) -> None:
    bg = realm_asset(patrons[-1]["key"], "ascended")
    full_background(c, bg, darken=0.91, position=(0.54, 0.48))
    page_header(c, f"Patron map / {part} of 2", "WHAT EACH PATRON MEASURES",
                "Choose no patron manually: every ladder watches its own kind of progress in parallel.",
                accent=CYAN if part == 1 else GOLD)

    card_h, gap, top = 164, 9, 824
    for idx, patron in enumerate(patrons):
        guide = PATRON_GUIDES[patron["key"]]
        y = top - (idx + 1) * card_h - idx * gap
        color = HexColor(patron["accent"])
        rounded_panel(c, 24, y, 492, card_h, fill=CARD, stroke=color, radius=14)
        draw_fill_image(c, character_asset(patron["key"], 3), 34, y + 20, 116, 124,
                        position=(0.5, 0.45), quality=2)
        c.setFont("DIN", 16)
        c.setFillColor(INK)
        c.drawString(164, y + 132, patron["name"].upper())
        c.setFont("Mono", 6.2)
        c.setFillColor(color)
        c.drawRightString(502, y + 134, f"CHAPTER {guide['pages']}")
        draw_text(c, guide["summary"], 164, y + 111, 330, font="SF", size=8.0,
                  leading=10.0, color=INK, max_lines=4)
        c.setFont("Mono", 5.9)
        c.setFillColor(CYAN_CORE)
        c.drawString(164, y + 56, guide["lanes"].upper()[:92])
        draw_text(c, guide["tip"], 164, y + 38, 330, font="SF", size=7.2,
                  leading=8.8, color=MUTED, max_lines=3)


def draw_default_page(c: canvas.Canvas) -> None:
    bg = ASSETS / "TimeChamberHero.imageset" / "timechamber_hero.png"
    full_background(c, bg, darken=0.77, position=(0.55, 0.4))
    page_header(c, "Day zero", "WHAT COMES BY DEFAULT",
                "The exact fresh-install state, before the first badge lands.", accent=GREEN)

    # Vego + Vexeth hero pair.
    rounded_panel(c, 24, 666, 238, 172, fill=CARD, stroke=GREEN, radius=16)
    draw_fill_image(c, character_asset("vego", 0), 32, 674, 118, 118, position=(0.5, 0.44), quality=2)
    eyebrow(c, "Awake", 160, 808, GREEN, 7)
    c.setFont("DIN", 19)
    c.setFillColor(INK)
    c.drawString(160, 782, "VEGO")
    draw_text(c, "Starter patron. Visible and selectable from the first scan.",
              160, 763, 90, font="SF", size=8.2, leading=10.2, color=MUTED, max_lines=5)
    c.setFont("Mono", 7)
    c.setFillColor(CYAN)
    c.drawString(36, 686, "USER FORM: BASE / 0 PL")

    rounded_panel(c, 278, 666, 238, 172, fill=CARD, stroke=RED, radius=16)
    vexeth = ASSETS / "CharacterVexethForm1.imageset" / "character-vexeth-form-1.png"
    draw_fill_image(c, vexeth, 286, 674, 118, 118, position=(0.5, 0.44), quality=2)
    eyebrow(c, "Rival online", 414, 808, RED, 7)
    c.setFont("DIN", 19)
    c.setFillColor(INK)
    c.drawString(414, 782, "VEXETH I")
    draw_text(c, "Crimson Star appears by default. Later forms reveal only when you out-climb him.",
              414, 763, 90, font="SF", size=8.2, leading=10.2, color=MUTED, max_lines=6)

    # Scouter and realm.
    rounded_panel(c, 24, 458, 492, 178, fill=CARD_2, stroke=CYAN, radius=16)
    c.setFont("DIN", 17)
    c.setFillColor(INK)
    c.drawString(38, 608, "THE WORKING INSTRUMENT")
    draw_contain_image(c, scanner_variant("vego", "bronze"), 36, 492, 260, 106)
    draw_text(c, "The issued Vego instrument uses the bronze/iron chassis from day zero. Clean Break certifies that starter slot; later payouts visibly upgrade it to steel, gold, and prismatic.",
              310, 585, 188, font="SF", size=8.6, leading=11.0, color=MUTED, max_lines=7)

    rounded_panel(c, 24, 252, 492, 178, fill=CARD_2, stroke=GOLD, radius=16)
    nebula = ASSETS / "TimeChamberHero.imageset" / "timechamber_hero.png"
    draw_fill_image(c, nebula, 36, 264, 126, 150, position=(0.5, 0.52), quality=2)
    eyebrow(c, "Default realm", 180, 394, GOLD_PALE, 7)
    c.setFont("DIN", 22)
    c.setFillColor(INK)
    c.drawString(180, 365, "NEBULA VOID")
    draw_text(c, "It is selected on a fresh install. Four more free backdrops are immediately selectable; journey, domain, and special realms begin sealed.",
              180, 342, 312, font="SF", size=9.3, leading=12.0, color=MUTED, max_lines=5)

    rounded_panel(c, 24, 58, 492, 166, fill=VOID, stroke=LINE, radius=14, alpha=0.90)
    eyebrow(c, "Start moving", 38, 199, CYAN, 7)
    c.setFont("DIN", 16)
    c.setFillColor(INK)
    c.drawString(38, 174, "YOUR FIRST UNLOCKS COME FROM THREE PLACES")
    starts = [
        ("POWER", "2,000 PL", "Kindled form + Frostforge"),
        ("TRAINING", "1 WEEK / 10 WORKOUTS", "Verdant Ruin + Dust Barrens"),
        ("PATRONS", "FIRST BADGE", "A form slot, then scouter, then realm"),
    ]
    for idx, (title, gate, payoff) in enumerate(starts):
        x = 38 + idx * 154
        c.setFont("Mono", 6.2)
        c.setFillColor(CYAN if idx != 1 else GREEN)
        c.drawString(x, 144, title)
        c.setFont("DIN", 10.5)
        c.setFillColor(INK)
        c.drawString(x, 124, gate)
        draw_text(c, payoff, x, 106, 138, font="SF", size=6.9,
                  leading=8.3, color=MUTED, max_lines=3)


def draw_realm_gallery(c: canvas.Canvas) -> None:
    bg = ASSETS / "TimeChamberHero.imageset" / "timechamber_hero.png"
    full_background(c, bg, darken=0.84)
    page_header(c, "Day zero / realm picker", "5 REALMS ARE FREE ON DAY ZERO",
                "Nebula Void is selected first. Journey, domain, and special realms unlock through play.", accent=GOLD)
    cols, gap_x, gap_y = 2, 12, 10
    card_w = (PAGE_W - 2 * MARGIN - gap_x) / 2
    card_h = 202
    top = 824
    for idx, (title, path, is_default) in enumerate(FREE_REALMS):
        row, col = divmod(idx, cols)
        x = MARGIN + col * (card_w + gap_x)
        y = top - (row + 1) * card_h - row * gap_y
        if idx == len(FREE_REALMS) - 1:
            # Center the final single card.
            x = (PAGE_W - card_w) / 2
        stroke = GOLD if is_default else LINE
        rounded_panel(c, x, y, card_w, card_h, fill=CARD, stroke=stroke, radius=12)
        draw_fill_image(c, path, x + 5, y + 30, card_w - 10, card_h - 35,
                        position=(0.5, 0.52), darken=0.12, quality=2)
        c.setFont("DIN", 11.5)
        c.setFillColor(GOLD_PALE if is_default else INK)
        c.drawString(x + 10, y + 10, clean(title).upper())
        if is_default:
            c.setFont("Mono", 5.8)
            c.setFillColor(GREEN)
            c.drawRightString(x + card_w - 10, y + 11, "DEFAULT")


def draw_journey_realms_page(c: canvas.Canvas) -> None:
    bg = ASSETS / "Realm_abyss.imageset" / "art.png"
    full_background(c, bg, darken=0.86, position=(0.52, 0.48))
    page_header(c, "Realm map / account journey", "6 JOURNEY REALMS",
                "Shared milestones that open new session backdrops for every patron.", accent=GREEN)
    cols, gap_x, gap_y = 2, 12, 10
    card_w = (PAGE_W - 2 * MARGIN - gap_x) / 2
    card_h = 202
    top = 824
    for idx, (title, path, unlock, eta) in enumerate(JOURNEY_REALMS):
        row, col = divmod(idx, cols)
        x = MARGIN + col * (card_w + gap_x)
        y = top - (row + 1) * card_h - row * gap_y
        rounded_panel(c, x, y, card_w, card_h, fill=CARD, stroke=GREEN, radius=12)
        draw_fill_image(c, path, x + 5, y + 62, card_w - 10, card_h - 67,
                        position=(0.5, 0.52), darken=0.08, quality=2)
        c.setFont("DIN", 12.3)
        c.setFillColor(INK)
        c.drawString(x + 10, y + 43, clean(title).upper())
        c.setFont("Mono", 6.4)
        c.setFillColor(CYAN_CORE)
        c.drawString(x + 10, y + 25, clean(unlock).upper())
        c.setFillColor(GOLD_PALE)
        c.drawRightString(x + card_w - 10, y + 10, clean(eta).upper())
        c.setFillColor(MUTED)
        c.drawString(x + 10, y + 10, "EXPECTED")


def draw_special_realms_page(c: canvas.Canvas) -> None:
    bg = ASSETS / "Realm_high_orbit.imageset" / "art.png"
    full_background(c, bg, darken=0.86, position=(0.55, 0.48))
    page_header(c, "Realm map / feats", "4 SPECIAL REALMS",
                "Rival victories, comeback mastery, Zenith, and one full year.", accent=GOLD)
    cols, gap_x, gap_y = 2, 12, 12
    card_w = (PAGE_W - 2 * MARGIN - gap_x) / 2
    card_h = 244
    top = 824
    for idx, (title, path, unlock, eta) in enumerate(SPECIAL_REALMS):
        row, col = divmod(idx, cols)
        x = MARGIN + col * (card_w + gap_x)
        y = top - (row + 1) * card_h - row * gap_y
        rounded_panel(c, x, y, card_w, card_h, fill=CARD, stroke=GOLD, radius=12)
        draw_fill_image(c, path, x + 5, y + 92, card_w - 10, card_h - 97,
                        position=(0.5, 0.52), darken=0.08, quality=2)
        c.setFont("DIN", 12.3)
        c.setFillColor(INK)
        c.drawString(x + 10, y + 72, clean(title).upper())
        draw_text(c, clean(unlock).upper(), x + 10, y + 54, card_w - 20,
                  font="Mono", size=6.2, leading=7.8, color=CYAN_CORE, max_lines=2)
        c.setFont("Mono", 6.4)
        c.setFillColor(MUTED)
        c.drawString(x + 10, y + 11, "EXPECTED")
        c.setFillColor(GOLD_PALE)
        c.drawRightString(x + card_w - 10, y + 11, clean(eta).upper())

    rounded_panel(c, 24, 58, 492, 242, fill=VOID, stroke=CYAN, radius=14, alpha=0.92)
    eyebrow(c, "Catalog shape", 38, 276, CYAN, 7)
    c.setFont("DIN", 15)
    c.setFillColor(INK)
    c.drawString(38, 250, "8 CHARACTERS X 4 FORMS")
    c.drawString(38, 222, "8 CHASSIS X 4 MATERIALS + 4 SPECIAL SCOUTERS")
    c.setFillColor(GOLD_PALE)
    c.drawString(38, 186, "5 FREE + 6 JOURNEY + 8 DOMAIN X 4 STATES")
    c.drawString(38, 162, "+ 4 SPECIAL REALMS")
    c.setFont("Mono", 6.2)
    c.setFillColor(CYAN_CORE)
    c.drawString(38, 117, "SETT CATALOG V5.1 / COMPLETE PHONE GUIDE / AUG 20 2026")
    c.setFillColor(MUTED)
    c.drawString(38, 94, "DOMAIN ART + EVERY BADGE GATE APPEAR IN THE CHARACTER CHAPTERS")
    draw_text(c, "Domain realms and their four states appear inside each patron's visual ladder.",
              38, 76, 454, font="SF", size=7.2, leading=8.7, color=MUTED, max_lines=2)


def get_slot_rows(rows_by_patron: dict[str, list[dict]], patron_name: str) -> dict[str, dict[str, dict]]:
    result: dict[str, dict[str, dict]] = defaultdict(dict)
    for row in rows_by_patron[patron_name]:
        result[row["tier"]][reward_kind(row)] = row
    return result


def draw_rules_page(c: canvas.Canvas, rows: list[dict], rows_by_patron: dict[str, list[dict]]) -> None:
    bg = ASSETS / "Realm_year_one.imageset" / "art.png"
    full_background(c, bg, darken=0.80, position=(0.47, 0.50))
    page_header(c, "Badge reward ladder", "HOW BADGES PAY REWARDS",
                "Within every patron and rarity band: form badge -> scouter badge -> realm badge.", accent=CYAN)

    labels = [
        ("1", "FORM", "Character transformation"),
        ("2", "SCOUTER", "Instrument material"),
        ("3", "REALM", "Domain state"),
    ]
    for idx, (number, title, note) in enumerate(labels):
        x = 24 + idx * 168
        rounded_panel(c, x, 704, 156, 104, fill=CARD, stroke=CYAN if idx == 0 else GOLD if idx == 2 else STEEL, radius=14)
        c.setFont("DIN", 34)
        c.setFillColor(CYAN if idx == 0 else GOLD_PALE if idx == 2 else STEEL)
        c.drawString(x + 12, 754, number)
        c.setFont("DIN", 15)
        c.setFillColor(INK)
        c.drawString(x + 50, 765, title)
        draw_text(c, note, x + 50, 744, 94, font="SF", size=7.4, leading=9.2, color=MUTED, max_lines=3)

    # Pacing band.
    ranges = {}
    for tier in TIER_ORDER:
        weeks = [row["week"] for row in rows if row["tier"] == tier]
        ranges[tier] = (min(weeks), max(weeks))
    eyebrow(c, "Reference pace", 24, 674, CYAN, 7)
    c.setFont("DIN", 18)
    c.setFillColor(INK)
    c.drawString(24, 648, "A TWO-YEAR GAME, NOT A 30-DAY STREAK")
    x0, bar_y, total_w = 24, 596, 492
    spans = [0.17, 0.18, 0.22, 0.43]
    cursor = x0
    for tier, span in zip(TIER_ORDER, spans):
        w = total_w * span - 3
        c.setFillColor(TIER_COLORS[tier])
        c.setFillAlpha(0.86)
        c.roundRect(cursor, bar_y, w, 24, 5, fill=1, stroke=0)
        c.setFillAlpha(1)
        c.setFont("DIN", 8.5)
        c.setFillColor(VOID if tier in ("silver", "gold", "legendary") else INK)
        c.drawCentredString(cursor + w / 2, bar_y + 8, tier.upper())
        low, high = ranges[tier]
        c.setFont("Mono", 5.8)
        c.setFillColor(MUTED)
        c.drawCentredString(cursor + w / 2, bar_y - 11, f"WK {low}-{high}")
        cursor += total_w * span

    # Master glance cards.
    eyebrow(c, "Master glance", 24, 554, GOLD, 7)
    c.setFont("DIN", 17)
    c.setFillColor(INK)
    c.drawString(24, 530, "FIRST GATE -> FINAL GATE")
    for idx, patron in enumerate(PATRONS):
        row, col = divmod(idx, 2)
        x = 24 + col * 252
        y = 404 - row * 105
        rounded_panel(c, x, y, 240, 92, fill=CARD, stroke=HexColor(patron["accent"]), radius=12)
        slots = get_slot_rows(rows_by_patron, patron["name"])
        c.setFont("DIN", 13)
        c.setFillColor(INK)
        c.drawString(x + 10, y + 68, patron["name"].upper())
        c.setFont("Mono", 6.2)
        c.setFillColor(MUTED)
        c.drawRightString(x + 228, y + 70, patron["domain"].upper())
        start = slots["bronze"]
        final = slots["legendary"]
        start_line = f"START  F {start['form']['week']:>3} / S {start['scouter']['week']:>3} / R {start['realm']['week']:>3}"
        final_line = f"FINAL  F {final['form']['week']:>3} / S {final['scouter']['week']:>3} / R {final['realm']['week']:>3}"
        c.setFont("Mono", 7.4)
        c.setFillColor(CYAN_CORE)
        c.drawString(x + 10, y + 43, start_line)
        c.setFillColor(GOLD_PALE)
        c.drawString(x + 10, y + 24, final_line)
    c.setFont("Mono", 5.8)
    c.setFillColor(MUTED)
    c.drawString(24, 74, "F = FORM / S = SCOUTER / R = REALM / NUMBERS ARE EXPECTED WEEKS")
    draw_text(c, "Starter exception: Vego Form I and the bronze/iron working instrument ship on day zero. New Ceiling and Clean Break certify those slots; all later Vego rewards and every other patron reward pay new art normally.",
              24, 65, 492, font="SF", size=7.0, leading=8.5, color=GREEN, max_lines=3)
    draw_text(c, "Reference lifter: intermediate, 4 days/week, one missed week per 12, zero imported history. Every fixed group ask caps to enabled scope. Barok and Orin exclude disabled groups immediately; Gosi keeps a 28-day anti-toggle window.",
              24, 39, 492, font="SF", size=6.7, leading=8.1, color=MUTED, max_lines=3)


def draw_rival_and_user_forms_page(c: canvas.Canvas) -> None:
    bg = ASSETS / "Realm_crimson_court.imageset" / "art.png"
    full_background(c, bg, darken=0.79, position=(0.55, 0.48))
    page_header(c, "Parallel ladders", "PLAYER FORMS + VEXETH",
                "Two form systems sit outside the patron-specific badge ladders.", accent=RED)

    eyebrow(c, "The rival", 24, 824, RED, 7)
    c.setFont("DIN", 19)
    c.setFillColor(INK)
    c.drawString(24, 798, "VEXETH REVEALS WHEN YOU OUT-CLIMB HIM")
    rival_cards = [
        (1, "CRIMSON STAR", "DEFAULT", "Visible from day zero."),
        (2, "CRIMSON NOVA", "LIVE FORECAST", "Beat Form I after at least 21 days and 8 sessions in that form."),
        (3, "CRIMSON SINGULARITY", "LIVE FORECAST", "Beat Form II after another 21 days and 8 sessions in that form."),
    ]
    card_w, gap = 156, 12
    for idx, (form, name, eta, note) in enumerate(rival_cards):
        x = 24 + idx * (card_w + gap)
        rounded_panel(c, x, 530, card_w, 244, fill=CARD, stroke=RED, radius=14)
        asset = ASSETS / f"CharacterVexethForm{form}.imageset" / f"character-vexeth-form-{form}.png"
        draw_fill_image(c, asset, x + 8, 608, card_w - 16, 152, position=(0.5, 0.45), quality=2)
        c.setFont("DIN", 12.5)
        c.setFillColor(INK)
        c.drawString(x + 10, 588, name)
        c.setFont("Mono", 6.2)
        c.setFillColor(RED)
        c.drawString(x + 10, 572, eta)
        draw_text(c, note, x + 10, 553, card_w - 20, font="SF", size=7.1,
                  leading=8.8, color=MUTED, max_lines=3)

    rounded_panel(c, 24, 448, 492, 62, fill=VOID, stroke=RED, radius=12, alpha=0.90)
    c.setFont("Mono", 6.4)
    c.setFillColor(INK)
    c.drawString(36, 486, "REFERENCE PAYOFF")
    c.setFillColor(GOLD_PALE)
    c.drawString(36, 466, "FORM III VICTORY FREEZES / FIRST REBIRTH WAITS FOR COMPLETE VEGO GOLD")
    c.setFillColor(MUTED)
    c.drawRightString(504, 486, "STATE-DEPENDENT, NOT A FIXED TIMER")

    eyebrow(c, "The player", 24, 418, CYAN, 7)
    c.setFont("DIN", 19)
    c.setFillColor(INK)
    c.drawString(24, 392, "THE ENDLESS POWER-LEVEL FORM LADDER")
    forms = [
        ("BASE", player_form_asset("base"), "0 PL", "DEFAULT", GREEN),
        ("KINDLED", player_form_asset("kindled"), "2,000 PL", "~WK 1-2", CYAN),
        ("ASCENDANT", player_form_asset("ascendant"), "5,000 PL", "~WK 2-8", CYAN_CORE),
        ("RADIANT", player_form_asset("radiant"), "9,000 PL", "~WK 4 SIM", GOLD),
        ("ZENITH", zenith_rank_asset(1), "15,000 PL", "NOT CALIBRATED", white),
        ("ZENITH II+", zenith_rank_asset(2), "+7,500 PL EACH", "ENDLESS", HexColor("#9D8CFF")),
    ]
    for idx, (name, icon_path, threshold, eta, color) in enumerate(forms):
        row, col = divmod(idx, 2)
        x = 24 + col * 252
        y = 286 - row * 86
        rounded_panel(c, x, y, 240, 72, fill=CARD, stroke=color, radius=11)
        draw_contain_image(c, icon_path, x + 8, y + 8, 56, 56)
        c.setFont("DIN", 13)
        c.setFillColor(color)
        c.drawString(x + 72, y + 45, name)
        c.setFont("Mono", 7)
        c.setFillColor(INK)
        c.drawString(x + 72, y + 25, threshold)
        c.setFillColor(MUTED)
        c.drawRightString(x + 228, y + 25, eta)
    draw_text(c,
              "PL timing is strongly starting-strength dependent. Thresholds are exact, but the bounded v5.1 formula and independent Vexeth curve use live forecasts rather than static promises; Zenith and later forms intentionally have no locked ETA.",
              24, 56, 492, font="SF", size=7.5, leading=9.4, color=MUTED, max_lines=4)


def draw_vexeth_mechanics_page(c: canvas.Canvas) -> None:
    bg = ASSETS / "Realm_crimson_court.imageset" / "art.png"
    full_background(c, bg, darken=0.86, position=(0.52, 0.48))
    page_header(c, "Rival mechanics / exact contract", "HOW VEXETH IS BEATEN",
                "His forms are relative races, not fixed Power-Level walls.", accent=RED)

    rounded_panel(c, 24, 764, 492, 74, fill=VOID, stroke=RED, radius=14, alpha=0.93)
    eyebrow(c, "Live reading", 38, 816, RED, 7)
    c.setFont("DIN", 18)
    c.setFillColor(INK)
    c.drawString(38, 788, "VEXETH PL = FORM BASE x 1.005 ^ ACTIVE-WEEK EQUIVALENTS")
    c.setFont("Mono", 6.2)
    c.setFillColor(MUTED)
    c.drawRightString(502, 812, "CURRENT ENGINE FORMULA")

    steps = [
        ("01 / SEED", "Form I is visible on day zero. After 4 qualifying days, his real base becomes max(2,500, 1.35 x your settled PL). Settled PL divides out the 12-day opening ramp."),
        ("02 / CLIMB", "Each form compounds at a fixed 0.5% per active week. The curve is predetermined and never reads, copies, accelerates with, or slows to match your Power-Level pace."),
        ("03 / ACTIVE TIME", "Only ISO weeks containing at least one qualifying session accrue rival growth. An empty week adds zero. Once you train in the current week, that week is prorated by elapsed days."),
        ("04 / BREAK A FORM", "You must spend at least 21 days and 8 qualifying session-days in the current form, then finish a recompute with your PL strictly above his effective PL."),
        ("05 / WIN + REBIRTH", "Forms II and III open at ceil(1.12 x your PL). A Form-III victory freezes. First rebirth waits for all Vego Gold objectives; you then summon Form I at 1.25 x current PL, rounded up to 100."),
    ]
    y = 660
    for idx, (title, body) in enumerate(steps):
        color = RED if idx in (0, 3, 4) else CYAN
        rounded_panel(c, 24, y, 492, 88, fill=CARD, stroke=color, radius=12)
        c.setFont("DIN", 13)
        c.setFillColor(color)
        c.drawString(38, y + 60, title)
        draw_text(c, body, 138, y + 65, 360, font="SF", size=7.7,
                  leading=9.6, color=INK, max_lines=5)
        y -= 98

    rounded_panel(c, 24, 92, 492, 76, fill=VOID, stroke=GOLD, radius=12, alpha=0.93)
    c.setFont("DIN", 14)
    c.setFillColor(GOLD_PALE)
    c.drawString(38, 142, "BADGE PAYOFF / REFERENCE EXPECTATION")
    c.setFont("Mono", 7)
    c.setFillColor(INK)
    c.drawString(38, 120, "RIVAL SLAYER = FIRST TRUE FORM-III DEFEAT / LIVE FORECAST")
    c.drawString(38, 103, "SINGULARITY WITNESSED = SECOND TRUE FORM-III DEFEAT / LIVE FORECAST")


def draw_power_formula_page(c: canvas.Canvas) -> None:
    bg = ASSETS / "Realm_high_orbit.imageset" / "art.png"
    full_background(c, bg, darken=0.88, position=(0.55, 0.45))
    page_header(c, "Power mechanics / exact contract", "HOW POWER LEVEL IS CALCULATED",
                "Strength, recent work, and consistency - with separate high-rep lanes.", accent=CYAN)

    rounded_panel(c, 24, 750, 492, 88, fill=VOID, stroke=CYAN, radius=14, alpha=0.94)
    eyebrow(c, "Formula", 38, 816, CYAN_CORE, 7)
    c.setFont("DIN", 18)
    c.setFillColor(INK)
    c.drawString(38, 787, "PL = ROUND(4 x SS x (1 + 0.15V + 0.50C) x RAMP)")
    c.setFont("Mono", 6.1)
    c.setFillColor(MUTED)
    c.drawString(38, 767, "V = MIN(1, WVL / (6 x SS)) / C = 1 - 2^(-STREAK WEEKS / 12)")

    cards = [
        ("STRENGTH / 90 DAYS", "SS averages the best verified estimated 1RM across stable enabled strength regions, then scales that average to a six-region equivalent. Disabled body parts therefore do not permanently lower SS. A removed region stays in the denominator for 90 days and while recent evidence remains, blocking toggle-to-boost exploits. Core and Other never feed SS.", CYAN),
        ("RECENT WORK / 28 DAYS", "Verified effective-set load x credited reps is summed for 28 days, rested-surge sets count x1.25, then the total is divided by 4. Readiness fills at WVL = 6 x SS and can add at most 15% of the strength core, so extra volume cannot take over PL.", GREEN),
        ("CONSISTENCY + RAMP", "Every qualifying streak week fills part of a 50%-of-core allowance; half the remaining room fills every 12 weeks. There is no hard week cutoff. At maturity this is about 30% of total PL with full recent work, or 33% without it. A qualifying workout needs 25 active minutes and 8 valid working sets; a streak week needs 2 qualifying days. Opening ramp: 1/12 to 1 over 12 qualifying days.", GOLD),
    ]
    y = 602
    for title, body, color in cards:
        rounded_panel(c, 24, y, 492, 126, fill=CARD, stroke=color, radius=13)
        c.setFont("DIN", 14)
        c.setFillColor(color)
        c.drawString(38, y + 96, title)
        draw_text(c, body, 38, y + 73, 462, font="SF", size=8.0,
                  leading=10.2, color=INK, max_lines=7)
        y -= 140

    rounded_panel(c, 24, 92, 492, 220, fill=VOID, stroke=HexColor("#9D8CFF"), radius=14, alpha=0.94)
    eyebrow(c, "High-rep + calisthenics decision", 38, 284, HexColor("#B9AFFF"), 7)
    c.setFont("DIN", 16)
    c.setFillColor(INK)
    c.drawString(38, 257, "THE 12-REP CAP PROTECTS STRENGTH; IT DOES NOT DELETE THE SET")
    draw_text(c, "Sets from 1-100 reps are accepted. Reps 1-30 receive full PL-volume credit; reps 31-100 receive 25% credit each. A 100-rep set therefore earns 47.5 credited reps, while its e1RM remains capped at the 12-rep estimate.",
              38, 231, 462, font="SF", size=8.4, leading=10.7, color=INK, max_lines=6)
    draw_text(c, "Result: lateral raises and normal high-rep accessories count fully; push-ups, pull-ups, dips, and long calisthenics sets keep moving the volume lane; ultra-high reps cannot masquerade as maximal strength or linearly farm PL. Raw workout tonnage still records the actual reps.",
              38, 164, 462, font="SF", size=8.1, leading=10.3, color=MUTED, max_lines=7)


def draw_orin_passage_page(c: canvas.Canvas) -> None:
    bg = realm_asset("orin", "sovereign")
    full_background(c, bg, darken=0.84, position=(0.54, 0.49))
    page_header(c, "Orin mechanics / exact contract", "HOW A PASSAGE WORKS",
                "No workout plan required. Maintain is a complete course.", accent=CYAN)

    stages = [
        ("baseline", "01 / DEPARTURE", "2 qualifying workouts", "Freeze one global Strength Trend under Bulk, Maintain, or Cut."),
        ("first_bearing", "02 / BEARING", "4 Active Weeks", "Each Active Week has qualifying workouts on 2 different days under that phase."),
        ("first_watch", "03 / LANDFALL", "8 Active Weeks", "Pass the phase-specific strength check; otherwise continue through Headwinds."),
    ]
    card_w, gap = 156, 12
    for idx, (key, title, count, body) in enumerate(stages):
        x = 24 + idx * (card_w + gap)
        rounded_panel(c, x, 586, card_w, 246, fill=CARD, stroke=CYAN, radius=14)
        draw_contain_image(c, badge_asset(key), x + 24, 682, 108, 108)
        c.setFont("DIN", 12.2)
        c.setFillColor(CYAN_CORE)
        c.drawString(x + 10, 658, title)
        c.setFont("Mono", 6.4)
        c.setFillColor(GOLD_PALE)
        c.drawString(x + 10, 641, count.upper())
        draw_text(c, body, x + 10, 620, card_w - 20, font="SF", size=7.3,
                  leading=9.0, color=INK, max_lines=4)

    eyebrow(c, "The three Landfall readings", 24, 552, GOLD_PALE, 7)
    phase_cards = [
        ("BULK", "101%", "Improve overall strength by at least 1%.", GOLD),
        ("MAINTAIN", "99%", "Retain at least 99% of departure strength.", CYAN),
        ("CUT", "95%", "Retain at least 95% while reducing.", GREEN),
    ]
    for idx, (phase, target, body, color) in enumerate(phase_cards):
        x = 24 + idx * (card_w + gap)
        rounded_panel(c, x, 398, card_w, 130, fill=VOID, stroke=color, radius=12, alpha=0.94)
        c.setFont("DIN", 13)
        c.setFillColor(color)
        c.drawString(x + 12, 496, phase)
        c.setFont("DIN", 27)
        c.setFillColor(INK)
        c.drawString(x + 12, 458, target)
        draw_text(c, body, x + 12, 438, card_w - 24, font="SF", size=7.3,
                  leading=8.9, color=MUTED, max_lines=3)

    rounded_panel(c, 24, 234, 492, 138, fill=CARD_2, stroke=HexColor("#9D8CFF"), radius=14)
    c.setFont("DIN", 16)
    c.setFillColor(HexColor("#B9AFFF"))
    c.drawString(38, 338, "HEADWINDS DOES NOT RESET THE VOYAGE")
    draw_text(c, "If the week-8 strength reading misses, the same Passage stays open and checks again after every 2 additional Active Weeks. A missed calendar week simply pauses. Switching Bulk / Maintain / Cut recharts only the unfinished Passage from a fresh two-workout baseline; completed Passages and earned stages remain.",
              38, 312, 462, font="SF", size=8.1, leading=10.2, color=INK, max_lines=7)

    rounded_panel(c, 24, 78, 492, 128, fill=VOID, stroke=CYAN, radius=14, alpha=0.94)
    c.setFont("DIN", 14)
    c.setFillColor(CYAN_CORE)
    c.drawString(38, 174, "GLOBAL STRENGTH TREND / FARM DEFENSE")
    draw_text(c, "Enabled strength regions receive equal weight; disabled regions are excluded. Each frozen exercise is compared only with itself, unrepeated readings stay neutral, and a newly substituted exercise starts neutral. One calendar week can credit once. Extra sets, same-day doubles, routine edits, and heavier exercise substitutions cannot accelerate the clock.",
              38, 150, 462, font="SF", size=7.8, leading=9.8, color=MUTED, max_lines=7)


def stage_reward_rows(patron_rows: list[dict], tier: str) -> tuple[dict, dict, dict]:
    tier_rows = [row for row in patron_rows if row["tier"] == tier]
    by_kind = {reward_kind(row): row for row in tier_rows}
    if set(by_kind) != {"form", "scouter", "realm"}:
        raise RuntimeError(f"Incomplete {tier} stage: {tier_rows}")
    return by_kind["form"], by_kind["scouter"], by_kind["realm"]


def draw_ladder_page(c: canvas.Canvas, patron: dict, patron_rows: list[dict]) -> None:
    bg = realm_asset(patron["key"], "ascended")
    full_background(c, bg, darken=0.78, position=(0.55, 0.5))
    guide = PATRON_GUIDES[patron["key"]]
    page_header(c, f"Character chapter {guide['pages']} / {patron['domain']}", patron["title"],
                f"{guide['summary']} {patron['realm']} has four states.",
                accent=HexColor(patron["accent"]))

    top = 828
    card_h, gap = 174, 10
    for stage, tier in enumerate(TIER_ORDER):
        y = top - (stage + 1) * card_h - stage * gap
        form_row, scouter_row, realm_row = stage_reward_rows(patron_rows, tier)
        rounded_panel(c, 24, y, 492, card_h, fill=CARD, stroke=TIER_COLORS[tier], radius=16, alpha=0.96)
        # Band and completion marker.
        c.setFont("DIN", 15)
        c.setFillColor(TIER_COLORS[tier])
        c.drawString(36, y + card_h - 24, tier.upper())
        c.setFont("Mono", 6.5)
        c.setFillColor(MUTED)
        completion_week = max(form_row["week"], scouter_row["week"], realm_row["week"])
        c.drawRightString(504, y + card_h - 22, f"BAND COMPLETE {eta_label(completion_week)}")

        # Form tile.
        draw_fill_image(c, character_asset(patron["key"], stage), 36, y + 32, 112, 112,
                        position=(0.5, 0.46), quality=2)
        c.setFont("DIN", 10.5)
        c.setFillColor(INK)
        c.drawString(36, y + 16, clean(form_name(form_row)).upper()[:24])
        c.setFont("Mono", 5.7)
        c.setFillColor(CYAN)
        c.drawString(36, y + 4, f"{form_row['badge'].upper()[:18]} / {eta_label(form_row['week'])}")

        # Scouter tile with actual chassis artwork.
        glass_x, glass_y, glass_w, glass_h = 160, y + 58, 214, 82
        c.setFillColor(VOID)
        c.setStrokeColor(TIER_COLORS[tier])
        c.setLineWidth(0.8)
        c.roundRect(glass_x, glass_y, glass_w, glass_h, 12, fill=1, stroke=1)
        c.setStrokeColor(HexColor(patron["accent"]))
        c.setStrokeAlpha(0.22)
        for gy in range(1, 4):
            c.line(glass_x + 10, glass_y + gy * glass_h / 4, glass_x + glass_w - 10, glass_y + gy * glass_h / 4)
        draw_contain_image(c, scanner_variant(patron["key"], tier), glass_x + 3, glass_y + 3, glass_w - 6, glass_h - 6)
        c.setFont("DIN", 10.5)
        c.setFillColor(INK)
        c.drawString(glass_x, y + 38, f"{tier.upper()} SCOUTER")
        c.setFont("Mono", 5.7)
        c.setFillColor(STEEL if tier == "silver" else TIER_COLORS[tier])
        c.drawString(glass_x, y + 24, f"{scouter_row['badge'].upper()[:24]} / {eta_label(scouter_row['week'])}")

        # Realm tile.
        state = realm_state(realm_row)
        draw_fill_image(c, realm_asset(patron["key"], state), 390, y + 32, 112, 112,
                        position=(0.55, 0.52), darken=0.05, quality=2)
        c.setFont("DIN", 10.5)
        c.setFillColor(INK)
        c.drawString(390, y + 16, state.upper())
        c.setFont("Mono", 5.5)
        c.setFillColor(GOLD_PALE if tier in ("gold", "legendary") else CYAN)
        c.drawString(390, y + 4, f"{realm_row['badge'].upper()[:18]} / {eta_label(realm_row['week'])}")

    if patron["key"] == "vego":
        c.setFont("Mono", 5.8)
        c.setFillColor(GREEN)
        c.drawString(24, 31, "VEGO FORM I + BRONZE/IRON SCOUTER ARE DEFAULT; THEIR BRONZE BADGES CERTIFY THEM.")
    elif patron["key"] == "orin":
        c.setFont("Mono", 5.8)
        c.setFillColor(CYAN_CORE)
        c.drawString(24, 31, "PASSAGES 1, 2, 4, AND 8 PAY DEPARTURE -> BEARING -> LANDFALL REWARDS.")


def draw_badge_card(c: canvas.Canvas, row: dict, x: float, y: float, w: float, h: float) -> None:
    tier = row["tier"]
    rounded_panel(c, x, y, w, h, fill=CARD, stroke=TIER_COLORS[tier], radius=13, alpha=0.97)
    icon = badge_asset(row["key"])
    draw_fill_image(c, icon, x + 14, y + h - 112, 96, 96, position=(0.5, 0.5), quality=2)

    c.setFont("Mono", 6.5)
    c.setFillColor(TIER_COLORS[tier])
    slot = {"form": "FORM", "scouter": "SCOUTER", "realm": "REALM"}[reward_kind(row)]
    c.drawString(x + 124, y + h - 24, f"{tier.upper()} / {slot}")
    c.setFont("DIN", 17)
    c.setFillColor(INK)
    c.drawString(x + 124, y + h - 50, row["badge"].upper()[:36])
    c.setFont("Mono", 7.2)
    c.setFillColor(GOLD_PALE)
    c.drawRightString(x + w - 14, y + h - 22, eta_label(row["week"]))

    c.setFont("Mono", 5.9)
    c.setFillColor(CYAN_CORE)
    c.drawString(x + 124, y + h - 72, "HOW TO EARN")
    draw_text(c, row["criterion"], x + 124, y + h - 90, w - 140,
              font="SF", size=9.0, leading=11.1, color=INK, max_lines=7)

    c.setFillColor(VOID)
    c.setStrokeColor(LINE)
    c.roundRect(x + 14, y + 13, w - 28, 46, 9, fill=1, stroke=1)
    c.setFont("Mono", 5.9)
    c.setFillColor(CYAN_CORE)
    reward = row["reward"].upper()
    c.drawString(x + 26, y + 42, "UNLOCKS")
    draw_text(c, reward, x + 86, y + 42, w - 112,
              font="SF", size=7.6, leading=9.1, color=MUTED, max_lines=2)


def draw_details_page(c: canvas.Canvas, patron: dict, patron_rows: list[dict], tiers: list[str], label: str) -> None:
    if len(tiers) != 1:
        raise RuntimeError("Readable guide pages render one rarity tier at a time")
    tier = tiers[0]
    bg_state = {"bronze": "threshold", "silver": "stirred",
                "gold": "sovereign", "legendary": "ascended"}[tier]
    full_background(c, realm_asset(patron["key"], bg_state), darken=0.86, position=(0.55, 0.5))
    title = f"{patron['name']} / {tier}"
    guide = PATRON_GUIDES[patron["key"]]
    subtitle = f"{label}. Badge -> exact requirement -> expected timing -> visual reward."
    page_header(c, f"Badge guide / {patron['domain']}", title,
                subtitle,
                accent=HexColor(patron["accent"]))
    selected = [row for row in patron_rows if row["tier"] in tiers]
    selected.sort(key=lambda row: (TIER_ORDER.index(row["tier"]), {"form": 0, "scouter": 1, "realm": 2}[reward_kind(row)]))
    card_h, gap, top = 224, 11, 824
    for idx, row in enumerate(selected):
        y = top - (idx + 1) * card_h - idx * gap
        draw_badge_card(c, row, 24, y, 492, card_h)
    c.setFont("Mono", 5.9)
    c.setFillColor(MUTED)
    c.drawString(24, 50, "EXPECTED DATES USE THE REFERENCE PACE; STARTING STRENGTH, EXERCISE HISTORY, AND MISSED WEEKS MOVE THEM.")
    c.setFillColor(CYAN_CORE)
    c.drawString(24, 36, clean(guide["tip"]).upper()[:126])


def draw_badge_audit_summary_page(c: canvas.Canvas, audit_rows: list[dict]) -> None:
    bg = ASSETS / "Realm_orin_ascended.imageset" / "art.png"
    full_background(c, bg, darken=0.87, position=(0.55, 0.48))
    page_header(c, "Full-coverage audit / 96 badges", "FEASIBILITY + PROGRESS UX",
                "Every badge has an ETA confidence, runtime state, and honest progress-display class.",
                accent=GOLD)

    dispositions = {name: sum(row["disposition"] == name for row in audit_rows)
                    for name in ("PASS", "WATCH", "REPAIRED", "ATTENTION")}
    complexities = {name: sum(row["complexity"] == name for row in audit_rows)
                    for name in ("SIMPLE", "ROLLING", "COMPOUND")}
    live = sum(row["runtime"] == "LIVE" for row in audit_rows)
    staged = len(audit_rows) - live

    summary = [
        ("PASS", dispositions["PASS"], GREEN),
        ("WATCH", dispositions["WATCH"], GOLD),
        ("REPAIRED", dispositions["REPAIRED"], CYAN),
        ("ATTENTION", dispositions["ATTENTION"], RED),
    ]
    for idx, (label, value, color) in enumerate(summary):
        x = 24 + idx * 126
        rounded_panel(c, x, 718, 114, 96, fill=CARD, stroke=color, radius=13)
        c.setFont("DIN", 25)
        c.setFillColor(color)
        c.drawCentredString(x + 57, 765, str(value))
        c.setFont("Mono", 6.2)
        c.setFillColor(INK)
        c.drawCentredString(x + 57, 739, label)

    rounded_panel(c, 24, 560, 492, 132, fill=VOID, stroke=CYAN, radius=14, alpha=0.93)
    eyebrow(c, "Progress-display contract", 38, 666, CYAN_CORE, 7)
    c.setFont("DIN", 13)
    c.setFillColor(INK)
    c.drawString(38, 638, f"SIMPLE {complexities['SIMPLE']}  /  ROLLING {complexities['ROLLING']}  /  COMPOUND {complexities['COMPOUND']}")
    draw_text(c, "SIMPLE can use one monotone x/y ring. ROLLING needs a current/best window plus a clear 'can regress' label. COMPOUND needs named sub-bars or a checklist; collapsing multiple gates into one percentage would hide the real blocker.",
              38, 615, 456, font="SF", size=7.8, leading=9.7, color=MUTED, max_lines=6)

    rounded_panel(c, 24, 390, 492, 144, fill=CARD, stroke=GREEN, radius=14)
    eyebrow(c, "Rules fixed in this pass", 38, 508, GREEN, 7)
    fixes = [
        f"Six complete character ladders now use simple, shared counters; {dispositions['REPAIRED']} audited contracts are repaired in total.",
        "Luma uses Rested Workouts (exact 2-15-day gap), Recovery Weeks and user-marked Recovery Cycles; full weeks off can be deliberate deloads.",
        "Every group-based badge uses enabled groups/regions, capped to the enabled count, with a 28-day anti-toggle grace.",
        "High-rep sets up to 100 remain valid; strength caps at 12 and PL-volume tapers after 30.",
    ]
    y = 482
    for item in fixes:
        c.setFillColor(GREEN)
        c.circle(40, y + 2, 2, fill=1, stroke=0)
        y = draw_text(c, item, 50, y + 5, 446, font="SF", size=7.6,
                      leading=9.2, color=INK, max_lines=2) - 6

    flagged = [row for row in audit_rows if row["disposition"] == "ATTENTION"]
    rounded_panel(c, 24, 166, 492, 198, fill=VOID, stroke=RED, radius=14, alpha=0.94)
    eyebrow(c, f"{len(flagged)} badge contracts need attention", 38, 338, RED, 7)
    draw_text(c, "The remaining catalog/evaluator mismatches stay visible. Badge Lab shows every blocker and replacement contract:",
              38, 315, 456, font="SF", size=7.5, leading=9.3, color=MUTED, max_lines=3)
    for idx, row in enumerate(flagged):
        col, line = divmod(idx, 5)
        x = 38 + col * 154
        y = 270 - line * 24
        c.setFont("DIN", 8.3)
        c.setFillColor(INK)
        c.drawString(x, y, row["badge"].upper()[:21])
        c.setFont("Mono", 6)
        c.setFillColor(RED)
        c.drawRightString(x + 142, y, RETUNE_REMEDIATIONS[row["key"]]["eta"].upper())

    c.setFont("Mono", 6.2)
    c.setFillColor(MUTED)
    c.drawString(24, 116, f"RUNTIME {live} LIVE / {staged} STAGED. REPAIRED MEANS THE AUDITED CONTRACT IS NOW IMPLEMENTED.")
    c.drawString(24, 100, "ATTENTION = VISIBLE CONTRACT MISMATCH OR A STAGED PROPOSAL AWAITING APPROVAL.")
    c.setFillColor(GREEN)
    c.drawString(24, 84, f"THE NEXT PAGES RECORD ALL {dispositions['REPAIRED']} IMPLEMENTED AND {len(flagged)} PENDING DECISIONS.")


def draw_remediation_strategy_page(c: canvas.Canvas, audit_rows: list[dict]) -> None:
    bg = ASSETS / "Realm_orin_ascended.imageset" / "art.png"
    full_background(c, bg, darken=0.89, position=(0.52, 0.48))
    page_header(c, "Audit remediation / decision record", "WHAT SHIPPED / WHAT IS HELD",
                "Implemented decisions and remaining flags stay explicit, testable, and visible.",
                accent=GREEN)

    repaired = sum(row["disposition"] == "REPAIRED" for row in audit_rows)
    attention = sum(row["disposition"] == "ATTENTION" for row in audit_rows)
    watch = sum(row["disposition"] == "WATCH" for row in audit_rows)
    staged = sum(row["runtime"] == "STAGED" for row in audit_rows)
    metrics = [
        ("IMPLEMENTED", repaired, GREEN),
        ("ATTENTION", attention, RED),
        ("WATCH", watch, STEEL),
        ("STAGED UX", staged, CYAN),
    ]
    for idx, (label, value, color) in enumerate(metrics):
        x = 24 + idx * 126
        rounded_panel(c, x, 724, 114, 88, fill=CARD, stroke=color, radius=13)
        c.setFont("DIN", 24)
        c.setFillColor(color)
        c.drawCentredString(x + 57, 765, str(value))
        c.setFont("Mono", 5.8)
        c.setFillColor(INK)
        c.drawCentredString(x + 57, 742, label)

    cards = [
        ("1 / RELEASE GATE", GREEN,
         f"The {repaired} implemented retunes now have deterministic evaluators, visible progress, patron routing and regression coverage. Keep staged work sealed and live mismatches visibly flagged until the same bar is met."),
        ("2 / ETA CONTRACT", GOLD,
         "Replace false single-week promises with P50 bands. Event badges say CONDITIONAL; Vexeth badges use a live forecast; every estimate shows its training-frequency and absence assumptions."),
        ("3 / PROGRESS CONTRACT", CYAN,
         "SIMPLE gets one ring. ROLLING gets current/best window plus a can-regress label. COMPOUND gets named sub-bars. EVENT adds WAITING, ACTIVE and RECLAIM states."),
        ("4 / SIMULATION GATE", GREEN,
         "Replay 3/4/5-day plans, 0/1/2 missed weeks per 12, cuts, deloads, travel, bodyweight-only training and 3-6 enabled regions. Reject order inversions at P50."),
    ]
    y_values = [568, 422, 276, 130]
    for (title, color, body), y in zip(cards, y_values):
        rounded_panel(c, 24, y, 492, 124, fill=VOID, stroke=color, radius=14, alpha=0.94)
        eyebrow(c, title, 38, y + 100, color, 6.8)
        draw_text(c, body, 38, y + 76, 458, font="SF", size=8.1,
                  leading=10.2, color=INK, max_lines=5)

    c.setFont("Mono", 5.8)
    c.setFillColor(MUTED)
    c.drawString(24, 100, "DECISION STATUS IS SHOWN PER BADGE: IMPLEMENTED / PENDING REVIEW. NO SILENT PLACEHOLDERS.")


def draw_watch_rollout_page(c: canvas.Canvas, audit_rows: list[dict]) -> None:
    bg = ASSETS / "Realm_nyra_ascended.imageset" / "art.png"
    full_background(c, bg, darken=0.90, position=(0.52, 0.46))
    page_header(c, "Audit remediation / rollout", "WATCH + STAGED DELIVERY PLAN",
                "The medium-confidence queue gets ranges and simulation; staged work ships in evidence-backed waves.",
                accent=STEEL)

    staged_pass = sum(row["runtime"] == "STAGED" and row["disposition"] == "PASS"
                      for row in audit_rows)
    staged_watch = sum(row["runtime"] == "STAGED" and row["disposition"] == "WATCH"
                       for row in audit_rows)
    staged_attention = sum(row["runtime"] == "STAGED" and row["disposition"] == "ATTENTION"
                           for row in audit_rows)
    waves = [
        ("WAVE A", staged_pass, GREEN, "Staged PASS. Build shared receipts, evaluator tests and migrations; ship only when reward ordering stays intact."),
        ("WAVE B", staged_watch, STEEL, "Staged WATCH. Add P10/P50/P90 bands and per-user forecasts before implementation approval."),
        ("WAVE C", staged_attention, RED, "Needs ATTENTION. Approve the proposed replacements in Badge Lab, then rerun the full simulation matrix."),
    ]
    card_w, gap = 158, 9
    for idx, (label, count, color, body) in enumerate(waves):
        x = 24 + idx * (card_w + gap)
        rounded_panel(c, x, 548, card_w, 188, fill=CARD, stroke=color, radius=14)
        eyebrow(c, label, x + 14, 708, color, 6.8)
        c.setFont("DIN", 32)
        c.setFillColor(color)
        c.drawString(x + 14, 661, str(count))
        c.setFont("Mono", 5.7)
        c.setFillColor(MUTED)
        c.drawString(x + 14, 642, "BADGES")
        draw_text(c, body, x + 14, 618, card_w - 28, font="SF", size=7.0,
                  leading=8.8, color=INK, max_lines=7)

    staged = [row for row in audit_rows if row["runtime"] == "STAGED"]
    staged_complexities = {name: sum(row["complexity"] == name for row in staged)
                           for name in ("SIMPLE", "ROLLING", "COMPOUND")}
    rounded_panel(c, 24, 334, 492, 188, fill=VOID, stroke=CYAN, radius=14, alpha=0.94)
    eyebrow(c, f"Build once / use for all {len(staged)} staged badges", 38, 494, CYAN_CORE, 6.8)
    draw_text(c,
              f"Staged complexity: {staged_complexities['SIMPLE']} SIMPLE / {staged_complexities['ROLLING']} ROLLING / {staged_complexities['COMPOUND']} COMPOUND. Build one BadgeProgressReceipt model, one rolling-window card, one compound checklist and one event-state overlay before adding bespoke screens.",
              38, 468, 458, font="SF", size=8.1, leading=10.2, color=INK, max_lines=5)
    draw_text(c,
              "Promotion checklist: deterministic award / honest partial progress / regression explanation / enabled-group scope / anti-toggle grace / ETA band / neighbor-order test / historical migration.",
              38, 410, 458, font="Mono", size=6.2, leading=8.0, color=MUTED, max_lines=4)

    live_watch = [row["badge"] for row in audit_rows
                  if row["runtime"] == "LIVE" and row["disposition"] == "WATCH"]
    rounded_panel(c, 24, 112, 492, 196, fill=CARD, stroke=STEEL, radius=14)
    eyebrow(c, f"{len(live_watch)} live WATCH badges / measure before changing", 38, 280, STEEL, 6.8)
    draw_text(c,
              "These are feasible, not broken. Instrument real completion distributions and replace the roadmap point estimate only when observed P50 or order differs materially.",
              38, 256, 458, font="SF", size=7.6, leading=9.4, color=MUTED, max_lines=3)
    for idx, name in enumerate(live_watch):
        col, line = divmod(idx, 5)
        x = 38 + col * 154
        y = 210 - line * 22
        c.setFont("DIN", 7.6)
        c.setFillColor(INK)
        c.drawString(x, y, name.upper()[:22])


def draw_remediation_cards_page(c: canvas.Canvas, rows: list[dict],
                                title: str, subtitle: str, ordinal_start: int) -> None:
    patron = PATRON_BY_NAME[rows[0]["patron"]]
    bg = realm_asset(patron["key"], "ascended")
    decisions = [RETUNE_REMEDIATIONS[row["key"]].get("decision", "PENDING")
                 for row in rows]
    accent = GREEN if all(decision == "IMPLEMENTED" for decision in decisions) else RED
    full_background(c, bg, darken=0.91, position=(0.54, 0.48))
    ordinal_end = ordinal_start + len(rows) - 1
    page_header(c, f"Badge remediation / {ordinal_start}-{ordinal_end} of {len(REMEDIATION_ORDER)}", title,
                subtitle, accent=accent)

    count = len(rows)
    card_h, gap = ((134, 7) if count == 5 else (160, 8))
    top = 824
    for idx, row in enumerate(rows):
        y = top - (idx + 1) * card_h - idx * gap
        fix = RETUNE_REMEDIATIONS[row["key"]]
        decision = fix.get("decision", "PENDING")
        stroke = GREEN if decision == "IMPLEMENTED" else RED
        rounded_panel(c, 24, y, 492, card_h, fill=CARD, stroke=stroke, radius=12, alpha=0.97)

        title_y = y + card_h - 27
        c.setFont("DIN", 11.2)
        c.setFillColor(INK)
        c.drawString(38, title_y, f"{ordinal_start + idx:02d} / {row['badge'].upper()}"[:40])
        c.setFont("Mono", 5.8)
        c.setFillColor(stroke)
        c.drawRightString(502, title_y,
                          f"{row['runtime']} / {decision} / {fix['eta'].upper()}")

        if count == 5:
            problem_label_y, problem_text_y = y + 88, y + 76
            fix_label_y, fix_text_y = y + 50, y + 38
            max_problem, max_fix = 2, 2
        else:
            problem_label_y, problem_text_y = y + 108, y + 94
            fix_label_y, fix_text_y = y + 62, y + 48
            max_problem, max_fix = 2, 3

        c.setFont("Mono", 5.6)
        c.setFillColor(RED)
        c.drawString(38, problem_label_y, "WHY IT FAILS")
        draw_text(c, fix["problem"], 38, problem_text_y, 458, font="SF", size=6.7,
                  leading=7.8, color=MUTED, max_lines=max_problem)

        c.setFont("Mono", 5.6)
        c.setFillColor(GREEN)
        fix_label = ("IMPLEMENTED FIX" if decision == "IMPLEMENTED"
                     else "APPROVED DESIGN" if decision == "APPROVED"
                     else "PROPOSED FIX")
        c.drawString(38, fix_label_y, fix_label)
        draw_text(c, fix["proposal"], 38, fix_text_y, 458, font="SF", size=6.7,
                  leading=7.8, color=INK, max_lines=max_fix)

        c.setFont("Mono", 5.3)
        c.setFillColor(CYAN_CORE)
        c.drawString(38, y + 12, f"VALIDATE / {fix['validation']}"[:150])

    c.setFont("Mono", 5.6)
    c.setFillColor(MUTED)
    c.drawString(24, 88, "PENDING = VISIBLE IN BADGE LAB; STAGED STAYS SEALED AND LIVE MISMATCHES STAY FLAGGED UNTIL REPLACED.")


def draw_badge_audit_page(c: canvas.Canvas, patron: dict, rows: list[dict]) -> None:
    bg = realm_asset(patron["key"], "threshold")
    full_background(c, bg, darken=0.91, position=(0.55, 0.48))
    page_header(c, f"96-badge audit / {patron['domain']}", f"{patron['name']} / ALL 12",
                "ETA = reference intermediate. Status = feasibility. UX = honest progress complexity.",
                accent=HexColor(patron["accent"]))
    disposition_colors = {"PASS": GREEN, "WATCH": GOLD,
                          "REPAIRED": CYAN, "ATTENTION": RED}
    runtime_colors = {"LIVE": CYAN_CORE, "STAGED": MUTED}
    ordered = sorted(rows, key=lambda row: (row["week"], TIER_ORDER.index(row["tier"])))
    row_h, gap, top = 57, 4, 826
    for idx, row in enumerate(ordered):
        y = top - (idx + 1) * row_h - idx * gap
        status_color = disposition_colors[row["disposition"]]
        rounded_panel(c, 24, y, 492, row_h, fill=CARD, stroke=status_color, radius=10, alpha=0.97)
        draw_fill_image(c, badge_asset(row["key"]), 30, y + 7, 43, 43,
                        position=(0.5, 0.5), quality=2)
        c.setFont("DIN", 10.2)
        c.setFillColor(INK)
        c.drawString(82, y + 38, row["badge"].upper()[:34])
        c.setFont("Mono", 5.5)
        c.setFillColor(TIER_COLORS[row["tier"]])
        c.drawString(82, y + 25, f"{row['tier'].upper()} / {eta_label(row['week'])}")
        c.setFillColor(runtime_colors[row["runtime"]])
        c.drawString(190, y + 25, row["runtime"])
        c.setFillColor(status_color)
        c.drawString(238, y + 25, row["disposition"])
        c.setFillColor(HexColor("#B9AFFF") if row["complexity"] == "COMPOUND" else CYAN)
        c.drawString(292, y + 25, row["complexity"])
        c.setFillColor(MUTED)
        c.drawRightString(504, y + 38, f"CONF {row['confidence'].upper()}")
        draw_text(c, row["criterion"], 82, y + 12, 422, font="SF", size=5.9,
                  leading=7.1, color=MUTED, max_lines=2)

    c.setFont("Mono", 5.7)
    c.setFillColor(MUTED)
    c.drawString(24, 50, "REPAIRED = IMPLEMENTED / ATTENTION = CONTRACT MISMATCH OR PROPOSAL / WATCH = MEASURE")
    c.drawString(24, 36, "COMPOUND PROGRESS MUST SHOW ITS SUB-GATES; ROLLING PROGRESS MUST DISCLOSE REGRESSION.")


def build() -> Path:
    TMP.mkdir(parents=True, exist_ok=True)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    register_fonts()
    rows = parse_chart()
    rows_by_patron: dict[str, list[dict]] = defaultdict(list)
    for row in rows:
        rows_by_patron[row["patron"]].append(row)

    expected = set(PATRON_BY_NAME)
    if set(rows_by_patron) != expected:
        raise RuntimeError(f"Patron mismatch: {set(rows_by_patron)} vs {expected}")
    for patron, patron_rows in rows_by_patron.items():
        if len(patron_rows) != 12:
            raise RuntimeError(f"{patron} has {len(patron_rows)} rows")
        for row in patron_rows:
            badge_asset(row["key"])
    for patron in PATRONS:
        for stage in range(4):
            character_asset(patron["key"], stage)
        for state in ["threshold", "stirred", "sovereign", "ascended"]:
            realm_asset(patron["key"], state)
        if patron["key"] == "orin":
            orin_scanner_asset()
        else:
            scanner_asset(patron["key"])
    for key in ("base", "kindled", "ascendant", "radiant", "zenith"):
        player_form_asset(key)

    c = canvas.Canvas(str(OUT), pagesize=(PAGE_W, PAGE_H), pageCompression=1)
    c.setTitle("Sett v5.1 Complete Progression Guide - Phone Edition")
    c.setAuthor("Sett / Codex")
    c.setSubject("Player progression, default unlocks, Power Level, Vexeth, realms, patrons, badges, and expected timing")
    page_no = 1

    draw_cover(c)
    footer(c, page_no)
    c.showPage(); page_no += 1

    draw_start_here_page(c)
    footer(c, page_no, "SETT / COMPLETE GUIDE / START HERE")
    c.showPage(); page_no += 1

    draw_default_page(c)
    footer(c, page_no)
    c.showPage(); page_no += 1

    draw_rules_page(c, rows, rows_by_patron)
    footer(c, page_no)
    c.showPage(); page_no += 1

    draw_counting_rules_page(c)
    footer(c, page_no, "SETT / COMPLETE GUIDE / DEFINITIONS")
    c.showPage(); page_no += 1

    draw_power_formula_page(c)
    footer(c, page_no, "SETT / POWER-LEVEL FORMULA")
    c.showPage(); page_no += 1

    draw_rival_and_user_forms_page(c)
    footer(c, page_no, "SETT / PLAYER FORMS + VEXETH")
    c.showPage(); page_no += 1

    draw_vexeth_mechanics_page(c)
    footer(c, page_no, "SETT / VEXETH MECHANICS")
    c.showPage(); page_no += 1

    draw_realm_gallery(c)
    footer(c, page_no, "SETT / FREE REALMS")
    c.showPage(); page_no += 1

    draw_journey_realms_page(c)
    footer(c, page_no, "SETT / JOURNEY REALMS")
    c.showPage(); page_no += 1

    draw_special_realms_page(c)
    footer(c, page_no, "SETT / SPECIAL REALMS")
    c.showPage(); page_no += 1

    draw_patron_compass_page(c, PATRONS[:4], 1)
    footer(c, page_no, "SETT / PATRON MAP / 1 OF 2")
    c.showPage(); page_no += 1

    draw_patron_compass_page(c, PATRONS[4:], 2)
    footer(c, page_no, "SETT / PATRON MAP / 2 OF 2")
    c.showPage(); page_no += 1

    for patron in PATRONS:
        patron_rows = rows_by_patron[patron["name"]]
        draw_ladder_page(c, patron, patron_rows)
        footer(c, page_no, f"SETT / {patron['name'].upper()} / VISUAL LADDER")
        c.showPage(); page_no += 1

        if patron["key"] == "orin":
            draw_orin_passage_page(c)
            footer(c, page_no, "SETT / ORIN / PASSAGE MECHANICS")
            c.showPage(); page_no += 1

        tier_labels = {
            "bronze": "FOUNDATION - LEARN THE PATRON'S CORE LOOP",
            "silver": "MOMENTUM - REPEAT THE LOOP WITH MORE DEPTH",
            "gold": "MASTERY - PROVE THE SYSTEM ACROSS A FULL TRAINING SEASON",
            "legendary": "LONG GAME - TURN THE PATRON'S VIRTUE INTO A BODY OF WORK",
        }
        for tier in TIER_ORDER:
            draw_details_page(c, patron, patron_rows, [tier], tier_labels[tier])
            footer(c, page_no, f"SETT / {patron['name'].upper()} / {tier.upper()} BADGES")
            c.showPage(); page_no += 1

    c.save()
    return OUT


if __name__ == "__main__":
    path = build()
    print(path)
