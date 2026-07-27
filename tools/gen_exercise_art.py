#!/usr/bin/env python3
"""Generate sett exercise art, achievement sigils, tab glyphs, and realms.

Usage:
  python3 tools/gen_exercise_art.py probe          # July 2026 three-image probe
  python3 tools/gen_exercise_art.py all            # generate every missing asset
  python3 tools/gen_exercise_art.py batch1         # new lower-body muscle icons
  python3 tools/gen_exercise_art.py muscle-regens  # three hard-cropped muscle fixes
  python3 tools/gen_exercise_art.py badges         # every achievement sigil
  python3 tools/gen_exercise_art.py badges2        # twelve round-two sigils
  python3 tools/gen_exercise_art.py badge3-probe   # 5-key rarity-cue probe before the wave
  python3 tools/gen_exercise_art.py badges3        # 21 relative-catalog sigils (15 new + 6 regen)
  python3 tools/gen_exercise_art.py forms          # five form emblems
  python3 tools/gen_exercise_art.py tabs            # eight chroma-key tab glyphs
  python3 tools/gen_exercise_art.py realms          # five 9:16 realm backdrops
  python3 tools/gen_exercise_art.py only <key> ... # (re)generate specific keys
Key: GEMINI_API_KEY env var, or GEMINI_API_KEY=... line in sett-v2/.env
"""
import base64, json, os, sys, time, urllib.request, urllib.error

MODEL = os.environ.get("ART_MODEL", "gemini-2.5-flash-image")
OUT = os.environ.get("ART_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "exercise-art")
os.makedirs(OUT, exist_ok=True)

def api_key():
    k = os.environ.get("GEMINI_API_KEY")
    if k:
        return k.strip()
    env = "/Users/borja/Projects/sett-v2/.env"
    if os.path.exists(env):
        for line in open(env):
            if line.strip().startswith("GEMINI_API_KEY="):
                return line.strip().split("=", 1)[1].strip().strip('"').strip("'")
    sys.exit("GEMINI_API_KEY not found (env var or sett-v2/.env)")

# One locked style block so all exercise icons read as one set. v3: a tight CLOSE-UP framed
# on the WORKING REGION (upper vs lower body vs core) so ONE big bold subject fills the
# frame — legible at 40pt where a full-body long shot turns to mud. Faceless original
# energy-silhouette; working muscles blaze from within (the emphasis).
STYLE_BASE = (
    "Square 1:1 BOLD ICON, full-bleed on a solid very dark navy background (#0a0d12) "
    "that fills the whole canvas edge to edge. The #0a0d12 dark navy MUST bleed into all "
    "four corners and touch every edge — NEVER a white or light square, NEVER a rounded-"
    "rectangle app-icon frame, NEVER a border ring or matte around the art. An ORIGINAL "
    "abstract ENERGY WARRIOR: a completely FACELESS matte near-black form — no facial "
    "features, no skin tone, no clothing — rim-lit in electric cyan (#64D2FF) and wrapped "
    "in a crackling cyan-white aura. COLOR LOCK: the rim light and aura are ALWAYS electric "
    "CYAN-WHITE (#64D2FF), never gold, yellow or orange. ONLY the explicitly named primary "
    "working muscle or designated strike-point subject may blaze from WITHIN in molten gold "
    "(#FFD60A), like magma through cracked armor — it is the single hottest, brightest "
    "region; every other area stays matte near-black and gold NEVER leaks elsewhere. "
    "PALETTE LOCK: background #0a0d12, cyan rim/aura #64D2FF, working-target gold #FFD60A. "
    "Crimson #FF453A is Vexeth-only and MUST NOT appear anywhere in this icon. "
    "This is an ICON, NOT a scene: ONE single big bold subject, thick simple shapes, "
    "cel-shaded glow, extreme high contrast. It MUST stay instantly recognizable when "
    "shrunk to a 40x40 pixel thumbnail — if a detail would "
    "disappear at 40px, do not draw it. Absolutely NO text, NO watermark, NO background "
    "scenery, NO floor, and NO tiny distant full-body long shot. Completely original "
    "design — must NOT resemble any existing anime, manga or video-game character. "
)

# Per-region framing: crop the composition to the half of the body that's working, so it
# fills the frame. The equipment in the cropped-out half is simply not shown.
REGION_CROP = {
    "upper": (
        "COMPOSITION: an extreme CLOSE-UP framed on the UPPER BODY — the chest, shoulders, "
        "upper back and arms FILL the entire frame, cropped around the waist so the legs are "
        "NOT shown. The torso and arms performing the movement fill the frame. "
    ),
    "lower": (
        "COMPOSITION: an extreme CLOSE-UP framed on the LOWER BODY — the hips, glutes and "
        "powerful thighs down past the knees FILL the entire frame, cropped around the waist "
        "so the head, chest and arms are NOT shown. The driving legs performing the movement "
        "fill the frame. "
    ),
    "core": (
        "COMPOSITION: an extreme CLOSE-UP framed on the TORSO and MIDSECTION — the abdominal "
        "core fills the entire frame, cropped above the chest and below the hips. "
    ),
    "full": (
        "COMPOSITION: the warrior fills the entire frame in a bold heroic power stance. "
    ),
}

STYLE_TAIL = (
    "KEY LIGHTING: ONLY the primary working muscles for this movement blaze from WITHIN the "
    "form in molten gold, like magma through cracked armor — the single hottest brightest "
    "region of the image; keep every other area dark near-black and NEVER let the gold leak "
    "onto the core unless the core is the target. "
)
# Equipment clause is conditional. Weighted movements must keep the scene's exact implement
# count (many lifts genuinely use a pair); bodyweight supports such as a pull-up bar are not
# free-weight equipment and remain visible when the pose requires them.
EQUIP_WEIGHTED = (
    "Show ONLY the exact implement type and count explicitly required by this movement "
    "(barbell / dumbbell pair / cable handle / machine pad). Make each implement unmistakable, "
    "with a bold silhouette thicker than any small aura detail, and crop unrelated equipment out. "
)
EQUIP_BODYWEIGHT = (
    "This is a BODYWEIGHT movement — show NO equipment, NO barbell, NO dumbbell at all, just the "
    "bare working muscles of the body. "
)
EQUIP_BODYWEIGHT_SUPPORT = (
    "This is a BODYWEIGHT movement — show NO barbell, dumbbell, plate, cable, or weighted "
    "implement. Show ONLY the single essential support named in the pose (pull-up bar, parallel "
    "bars, or bodyweight bench/pad), rendered as a simple subordinate shape. "
)
BODYWEIGHT_SUPPORT = {"dips", "pullUp", "hangingLegRaise", "backExtension"}
BODYWEIGHT = {
    "pushUps", "dips", "pullUp", "crunches", "plank", "hangingLegRaise", "russianTwist",
    "backExtension", "muscle_chest", "muscle_triceps", "muscle_biceps", "muscle_shoulders",
    "muscle_back", "muscle_legs", "muscle_quadriceps", "muscle_hamstrings", "muscle_glutes",
    "muscle_calves", "muscle_core",
}
EQUIP_FORGE = (
    "Show ONLY the single anvil required by the forge emblem — no barbell, dumbbell, machine, "
    "or other gym equipment. "
)
TAIL_END = "The movement is: "

# Which body-half each icon frames — follows the catalog muscle group.
REGION = {}
for _k in ["flatBenchPress", "inclineBenchPress", "declineBenchPress", "chestFly", "hexPress",
           "chestPress", "pullAround", "pushUps", "dips", "tricepPushdown", "skullCrusher",
           "tricepExtension", "frenchPress", "bicepCurl", "inclineBicepCurl", "hammerBicepCurl",
           "preacherCurl", "concentrationCurl", "lateralRaise", "shoulderPress", "facePulls",
           "rearDeltFly", "frontRaise", "shrugs", "uprightRow", "latPulldown", "latPullover",
           "bentOverRow", "pullUp", "row", "deadlift", "backExtension",
           "muscle_chest", "muscle_triceps", "muscle_biceps", "muscle_shoulders", "muscle_back"]:
    REGION[_k] = "upper"
for _k in ["squat", "hackSquat", "bulgarianSplitSquat", "legExtension", "legCurl", "hipThrust",
           "sumoDeadlift", "romanianDeadlift", "standingCalfRaises", "seatedCalfRaises", "lunges",
           "legPress", "kickbacks", "muscle_legs", "muscle_quadriceps", "muscle_hamstrings",
           "muscle_glutes", "muscle_calves"]:
    REGION[_k] = "lower"
for _k in ["crunches", "plank", "hangingLegRaise", "russianTwist", "farmersCarry", "muscle_core"]:
    REGION[_k] = "core"
REGION["muscle_other"] = "full"

# Camera/composition overrides for movements that are NOT a frontal standing close-up.
# These REPLACE the region crop so lying / hanging / prone poses can't read as standing —
# the #1 accuracy failure (a lying bench press rendering as a standing overhead press).
_LYING = ("COMPOSITION: a SIDE-PROFILE view of the warrior LYING DOWN HORIZONTALLY on a bench, "
          "the reclining body stretched across and filling the frame. The body is unmistakably "
          "HORIZONTAL — NOT standing, NOT seated upright. Show the bench line beneath the back. ")
_PRONE = ("COMPOSITION: a SIDE view of the warrior lying FACE-DOWN (prone) on a bench/pad, the "
          "horizontal body filling the frame — clearly prone and horizontal, never standing. ")
_HANG = ("COMPOSITION: the warrior HANGING vertically from a HIGH bar at the very top of the frame, "
         "both arms straight up overhead gripping the bar, the suspended body filling the frame below. ")
_BRIDGE = ("COMPOSITION: a SIDE view of the warrior HORIZONTAL in a hip bridge — shoulders on a bench, "
           "hips lifted into a flat tabletop, the body horizontal and filling the frame. ")
_PLANK = ("COMPOSITION: a SIDE view of the warrior HORIZONTAL in a forearm plank, the body one rigid "
          "straight beam parallel to the ground, forearms flat down, filling the frame. ")
_PUSHUP = ("COMPOSITION: a SIDE view of the warrior HORIZONTAL in a push-up, the rigid body forming "
           "one straight line parallel to the ground, both palms beneath the chest. The body fills "
           "the frame and is unmistakably prone — never standing or seated. ")
_CRUNCH = (
    "COMPOSITION: a tight SIDE THREE-QUARTER close-up of the warrior curled upward in a "
    "crunch. The head, hands-behind-head silhouette, ribcage, and hips form one bold compact "
    "C-curve that fills the frame; crop the legs rather than losing the curled pose. "
)
_RUSSIAN_TWIST = (
    "COMPOSITION: a bold SIDE THREE-QUARTER V-sit filling the frame from shoulders through "
    "both lifted feet. Keep the reclined torso, bent knees, feet visibly suspended, and "
    "clasped hands swung to one hip all readable as one compact silhouette. No floor. "
)
_CARRY = (
    "COMPOSITION: a FRONT THREE-QUARTER close crop from shoulders through mid-thigh. The "
    "braced torso fills the center while both straight arms and both heavy dumbbells remain "
    "fully visible at the sides; imply a strong walking stride without shrinking the figure. "
)
_DEADLIFT = (
    "COMPOSITION: a SIDE or REAR THREE-QUARTER close-up of a deep deadlift setup. The flat "
    "hinged back, hips, straight hanging arms, and barbell at mid-shin fill the frame; crop the "
    "head and feet rather than hiding the hinge or bar. The torso is pitched forward, NEVER "
    "upright at lockout. "
)
POSE_OVERRIDE = {
    "flatBenchPress": _LYING, "inclineBenchPress": _LYING, "declineBenchPress": _LYING,
    "hexPress": _LYING, "skullCrusher": _LYING,
    "legCurl": _PRONE, "backExtension": _PRONE,
    "hipThrust": _BRIDGE,
    "pullUp": _HANG, "hangingLegRaise": _HANG,
    "plank": _PLANK, "pushUps": _PUSHUP, "deadlift": _DEADLIFT,
    "crunches": _CRUNCH, "russianTwist": _RUSSIAN_TWIST, "farmersCarry": _CARRY,
    "muscle_quadriceps": (
        "COMPOSITION: extreme CLOSE-UP of the LOWER BODY ONLY — both thighs from hip to knee "
        "FILL the frame, cropped hard at the waist and at the knees. NO head, NO chest, NO "
        "shoulders, NO arms, NO lower legs, and NO feet. This is absolutely NOT a full-body "
        "figure: show only the cropped anatomical thigh region. "
    ),
    "muscle_hamstrings": (
        "COMPOSITION: extreme CLOSE-UP of the BACK of both thighs ONLY — a direct rear view "
        "cropped from the glute-fold down to the knees, with both rear thighs FILLING the "
        "frame. NO head, NO shoulders, NO torso, NO arms, NO lower legs, and NO calves. This "
        "is absolutely NOT a full-body figure: show only the cropped anatomical thigh region. "
    ),
    "muscle_glutes": (
        "COMPOSITION: a REAR THREE-QUARTER close-up from the braced waist through the upper "
        "thighs. The two glute muscles fill the center of the frame; head, chest, and arms "
        "are NOT shown. "
    ),
    "muscle_calves": (
        "COMPOSITION: extreme CLOSE-UP of both LOWER LEGS ONLY — a direct rear view cropped "
        "from the knees down to the ankles, raised onto tiptoe at calf-raise peak, with both "
        "lower legs FILLING the frame. NO head, NO shoulders, NO torso, NO arms, NO thighs, "
        "and NO feet detail. This is absolutely NOT a full-body figure: show only the cropped "
        "anatomical lower-leg region. "
    ),
    "muscle_other": (
        "COMPOSITION: an extreme CLOSE-UP centered on one descending fist striking one broad "
        "anvil. The fist, impact point, and anvil fill the frame; only a cropped suggestion of "
        "the warrior's near-black arm and torso remains behind them, with no legs or distant "
        "full-body figure. "
    ),
}

SCENES = {
    # chest
    "flatBenchPress": "lying flat on their back on the bench, pressing a loaded barbell straight up above the mid-chest to lockout",
    "inclineBenchPress": "reclined back on a clearly inclined bench (about 45 degrees), pressing a loaded barbell up and back over the upper chest",
    "declineBenchPress": "lying head-DOWN on a decline bench with the feet hooked at the raised high end, pressing a loaded barbell above the chest",
    "chestFly": "seated at a pec-deck fly machine, both padded arms sweeping together in front of the chest with the elbows flared out wide; the PECTORAL chest muscles blaze, the core stays dark",
    "hexPress": "lying flat on their back on the bench, pressing two dumbbells squeezed together and TOUCHING directly above the mid-chest, arms squeezing inward",
    "chestPress": "seated upright with the back planted against a chest-press machine pad, driving both handles HORIZONTALLY forward from mid-chest height to full arm extension — NEVER overhead and never lying on a bench; ONLY the two PECTORAL chest plates blaze molten gold, while shoulders, triceps, arms, abs, and the rest of the torso stay dark",
    "pullAround": "standing beside one low pulley with its cable visibly taut, sweeping ONE nearly-straight arm in a wide arc across and around the front of the torso at chest height — a cross-body cable pull, NOT a curl, row, or two-arm fly; ONLY the PECTORAL chest on the sweeping-arm side blazes molten gold, while the shoulder, arm, abs, and rest of the torso stay dark",
    "pushUps": "mid push-up in a rigid plank, palms on the ground, aura flaring along the back",
    # triceps
    "dips": "suspended between parallel bars at full lockout, legs tucked, triceps flexed",
    "tricepPushdown": "standing at a high cable that descends from the top of the frame to a straight bar, pressing it down to the thighs with the elbows pinned tight to the ribs",
    "skullCrusher": "lying flat on their back on the bench, lowering an EZ-bar toward the forehead with the upper arms fixed vertical and the elbows pointing up",
    "tricepExtension": "standing, both hands cupping ONE single dumbbell held low BEHIND the head with the elbows deeply BENT and pointing straight UP (mid-stretch, NOT locked out); ONLY the TRICEPS on the back of the upper arms blaze — this is an extension, not an overhead press",
    "frenchPress": "seated on a bench, both hands cupping ONE single dumbbell held vertically behind the head, elbows tight and pointing up, extending it upward; the TRICEPS blaze",
    # biceps
    "bicepCurl": "standing, curling a heavy dumbbell to shoulder height with a clenched fist, bicep bulging",
    "inclineBicepCurl": "reclined on an incline bench curling two dumbbells from a deep stretch",
    "hammerBicepCurl": "standing, curling two dumbbells with neutral hammer grip, forearms vertical",
    "preacherCurl": "seated at a preacher bench, upper arms on the pad, curling an EZ-bar up",
    "concentrationCurl": "seated and hunched forward, the working elbow braced against the inner thigh, curling a single dumbbell up; the bicep blazes",
    # shoulders
    "lateralRaise": "standing, raising two dumbbells straight out to the sides in a perfect T",
    "shoulderPress": "standing perfectly upright, pressing one loaded barbell vertically to a clear OVERHEAD lockout with both arms extended and the bar directly above the head — NEVER a horizontal chest press and never seated or lying; ONLY the two round DELTOID shoulder caps blaze molten gold, while triceps, traps, chest, arms, and core stay dark",
    "facePulls": "seen from a rear three-quarter view, standing and pulling one rope cable attachment toward both sides of the face with elbows flared high; ONLY the two REAR DELTOID caps and the compact upper-back rhomboid/trap zone blaze molten gold — upper arms, biceps, triceps, forearms, lats, chest and core stay dark",
    "rearDeltFly": "torso hinged forward about 90 degrees at the hips with a flat back, sweeping two dumbbells up and out to the sides like spreading wings; the REAR delts and upper back blaze",
    "frontRaise": "SIDE view, standing, the working arm fully STRAIGHT (elbow locked) raising a dumbbell directly out in FRONT to shoulder height, dumbbell at eye level, arm parallel to the floor; the SAME front delt doing the lift blazes — the other arm rests at the side",
    "shrugs": "standing with both arms hanging straight DOWN at the sides holding heavy dumbbells, the shoulders shrugged hard up toward the ears; the TRAPS (neck-to-shoulder ridge) blaze",
    "uprightRow": "standing, pulling a barbell with a narrow grip vertically up the FRONT of the torso to chin height, the elbows flared high above the wrists; the traps and side delts blaze",
    # back
    "latPulldown": "rear three-quarter view, seated at a lat pulldown machine gripping the wide overhead bar and pulling it down behind toward the upper back; the LATS and back muscles flare wide and blaze molten gold",
    "latPullover": "standing under a high cable/pulley above, sweeping straight arms in an arc from overhead down toward the thighs; the LATS on the sides of the back blaze",
    "bentOverRow": "SIDE view, torso hinged sharply forward to nearly parallel with the floor (flat back), knees soft, actively pulling a loaded barbell UP off arm's length INTO the waist with the elbows raised high behind the back; the mid-back and LATS blaze — NOT standing upright",
    "pullUp": "gripping a high overhead bar with the chin pulled ABOVE the bar, both arms overhead and bent, the body suspended below; the LATS and upper back blaze",
    "row": "SIDE view, seated at a cable-row station with a visible pulley stack in front, leaning back slightly and pulling a single handle horizontally INTO the stomach with the elbows driving straight back past the ribs; the mid-back and LATS blaze (NOT the abs) — NOT a standing barbell hold",
    "deadlift": "at the bottom of a conventional deadlift in a deep HIP HINGE, torso pitched forward with a flat back, hips behind the heels, knees only moderately bent, both arms hanging straight down to grip a huge loaded barbell at MID-SHIN — NEVER upright at lockout, never squatting, and never rowing the bar; ONLY the spinal erectors and broad BACK muscles from the lower back through the lats blaze molten gold, while glutes, hamstrings, quads, arms, chest, and abs stay dark",
    "backExtension": "lying face-DOWN prone on a 45-degree hyperextension bench, hips anchored on the pad, the torso rising into a proud arch; the lower back and glutes blaze",
    # legs
    "squat": "deep in a heavy barbell back squat, bar loaded with big plates, thighs parallel",
    "hackSquat": "on an angled hack-squat sled with the shoulder pads on top and the feet planted on the platform, driving up; the quads blaze",
    "bulgarianSplitSquat": "a side-view split stance, ONE leg forward and bent lunging deep while the REAR foot is propped up on top of a bench behind, holding a dumbbell in each hand; ONLY the FRONT quad and glute blaze",
    "legExtension": "seated on a leg extension machine, kicking the pad to full lockout",
    "legCurl": "lying face-DOWN flat prone on a leg-curl bench, the heels hooked UNDER the ankle pad and curling up toward the glutes; the hamstrings blaze",
    "hipThrust": "horizontal, the upper back braced on the edge of a bench and the hips bridged UP into a flat tabletop, a loaded barbell resting ACROSS the hips; the GLUTES blaze",
    "sumoDeadlift": "an extremely wide sumo stance with the knees flared out, both hands gripping the barbell INSIDE the knees, pulling up; the quads and glutes blaze",
    "romanianDeadlift": "torso hinged sharply forward at the hips with near-straight legs, the barbell sliding down the thighs; the HAMSTRINGS on the BACK of the thighs blaze",
    "standingCalfRaises": "standing on a raised block with both heels raised HIGH onto the balls of the feet on tiptoe (an obvious gap under the heels), holding a dumbbell; the calves blaze",
    "seatedCalfRaises": "side view, seated with a weight pad clamped on the knees and the heels lifting HIGH off a foot block; the calves blaze",
    "lunges": "mid walking lunge holding two dumbbells, rear knee kissing the ground",
    "legPress": "seated in a leg press machine, pressing a heavily loaded sled with both feet",
    "kickbacks": "leaning forward on a frame, driving ONE leg straight back against an ankle-cuff cable (no hand weights); the GLUTE and hamstring blaze",
    # core
    "crunches": "curled hard upward in a compact crunch with both hands behind the head; ONLY the six-pack abdominal core blazes molten gold — chest, arms and hips stay dark",
    "plank": "holding a forearm plank, the whole body a rigid straight beam parallel to the ground with the forearms flat down; the core blazes",
    "hangingLegRaise": "the torso extended down from the overhead bar and the legs raised to an L-sit; the lower abs blaze",
    "russianTwist": "NOT cross-legged, NOT meditating — reclined back in a V-sit with the knees bent and BOTH feet LIFTED, the torso rotated hard to ONE side with both hands clasped together and swung down to that hip; ONLY the abdominal core and side obliques blaze molten gold — chest, arms and legs stay dark",
    "farmersCarry": "walking upright in a powerful mid-stride while carrying exactly two massive dumbbells down at the sides; ONLY the braced abdominal core and side obliques blaze molten gold — shoulders, traps, arms, forearms and legs stay dark",
    # muscle-group emblems (custom-exercise defaults) — flex poses, no equipment.
    # Each names its glow target explicitly: ONLY that region burns molten gold.
    "muscle_chest": "facing the viewer, arms pressed together low in a most-muscular pose; ONLY the two big PECTORAL chest plates across the UPPER torso blaze molten gold — the abs and core stay completely dark",
    "muscle_triceps": "a rear three-quarter view with the BACK of the upper arm facing the camera and the arm locked out overhead; ONLY the TRICEPS horseshoe on the BACK of that upper arm blazes molten gold — the forearm, shoulder and rest of the body stay dark",
    "muscle_biceps": "a single arm flexed in a biceps pose, the forearm vertical and fist by the head; ONLY the round BICEP muscle BELLY on the front of the UPPER arm (between shoulder and elbow) balls up and blazes molten gold — the FOREARM, the fist and the elbow crook all stay completely DARK; the other arm rests at the side",
    "muscle_shoulders": "arms spread dead straight out to the sides in a T; ONLY the two round DELTOID caps at the very OUTER points of the shoulders blaze molten gold — the chest, arms, neck and traps stay dark",
    "muscle_back": "seen ENTIRELY FROM BEHIND — no face — hitting a rear lat spread with the two LATS flaring WIDE to the sides in a big V; ONLY the outer lat wings blaze molten gold, not the central spine",
    "muscle_legs": "rooted in a wide stance, fists at the hips; the ENTIRE QUADRICEPS on the front of BOTH thighs (from hip to knee) blaze molten gold — the torso and core stay dark",
    "muscle_quadriceps": "an extreme cropped view of both thighs only; ONLY the QUADRICEPS on the FRONT of both thighs from hip to knee blaze molten gold — hamstrings, glutes, calves, and every other area stay near-black",
    "muscle_hamstrings": "an extreme cropped rear view of both thighs only; ONLY the HAMSTRINGS on the BACK of both thighs from glute-fold to knee blaze molten gold — glutes, calves, and every other area stay near-black",
    "muscle_glutes": "seen from a rear three-quarter view with the hips braced; ONLY the two round GLUTE muscles of the buttocks blaze molten gold — the hamstrings below and lower back above stay dark",
    "muscle_calves": "an extreme cropped rear view of both lower legs at tiptoe calf-raise peak; ONLY the diamond-shaped CALF muscles on the BACK of both lower legs blaze molten gold — thighs, feet, and every other area stay near-black",
    "muscle_core": "standing braced, fists clenched at the sides; ONLY the six-pack ABDOMINAL grid on the belly blazes molten gold, everything else dark",
    "muscle_other": "the faceless energy warrior's fist hammering a glowing anvil dead-center; a bold burst of molten-gold sparks erupts from the strike point — ONLY the anvil and sparks blaze gold, while the warrior's fist, arm, and body stay matte near-black with a cyan rim; it reads immediately as make your own lift",
    "forge": "a single standalone cyan-rimmed near-black anvil being struck at dead-center into a bold burst of molten-gold sparks; ONLY the anvil's strike point and sparks blaze gold; no warrior, person, hand, face, or text",
}

FORGE_BASE = (
    "Square 1:1 BOLD ICON, full-bleed on a solid very dark navy background (#0a0d12) "
    "that fills the whole canvas edge to edge and touches all four corners — NEVER a white "
    "or light square, rounded-rectangle app-icon frame, border ring, or matte. ONE standalone "
    "ORIGINAL forge emblem fills the frame: a thick simple near-black anvil with an electric-"
    "cyan (#64D2FF) rim accent, cel-shaded glow, and extreme contrast. ONLY the explicitly "
    "named anvil strike point and sparks may glow molten gold (#FFD60A); gold must not leak "
    "elsewhere. Crimson #FF453A MUST NOT appear. No warrior, person, body, face, text, "
    "watermark, background scenery, or floor. It must read instantly at 40x40 pixels. "
    "Completely original; do not resemble an existing anime, manga, or video-game emblem. "
)

SIGIL_BASE = (
    "Square 1:1 BOLD ACHIEVEMENT SIGIL, full-bleed on a solid very dark navy background "
    "(#0a0d12) that fills the canvas edge to edge and touches all four corners. NEVER a "
    "white or light square, rounded-rectangle app-icon frame, outer border ring, or matte. "
    "ONE centered heraldic emblem in molten gold (#FFD60A) with a thin electric-cyan "
    "(#64D2FF) rim accent, cel-shaded, extreme contrast, and an engraved-relief feel. The "
    "emblem is a thick, simple iconographic symbol that remains instantly legible at 40x40 "
    "pixels. No text, letters, digits, watermark, background scenery, character portrait, "
    "patron likeness, or face. A faceless humanoid pictogram is allowed ONLY when the "
    "individual sigil explicitly requires one, and must remain a flat heraldic symbol rather "
    "than a warrior scene. Keep all ornament safely inside the canvas; the #0a0d12 background "
    "reaches every edge. PALETTE LOCK: #0a0d12 background, #FFD60A gold emblem, #64D2FF cyan accent; "
    "silver, prismatic, near-white, or crimson highlights appear ONLY when the individual "
    "rarity or form prompt explicitly requests them. Completely original design. The sigil is: "
)

# Patron names are tonal direction only. SIGIL_BASE forbids depicting a patron or face.
BADGE_PROMPTS = {
    "Badge_ignition": (
        "Ignition, bronze rarity with Nyra as tonal patron: a single spark igniting into a "
        "first flame, symbolizing the first-ever workout"
    ),
    "Badge_new_ceiling": (
        "New Ceiling, bronze rarity with Vego as tonal patron: a powerful upward arrow "
        "shattering a thick horizontal bar-line, symbolizing a first personal record breaking "
        "through the ceiling"
    ),
    "Badge_explorer": (
        "Explorer, bronze rarity with Gosi as tonal patron: a bold four-point compass rose over "
        "crossed dumbbells, symbolizing twenty different lifts explored"
    ),
    "Badge_limit_break": (
        "Limit Break, silver rarity with Vego as tonal patron: a heavy chain snapping at its "
        "center link with energy bursting through; use restrained brushed-steel and silver "
        "internal frame cues around the chain, never an outer app-icon frame"
    ),
    "Badge_million_pound_club": (
        "Million-Pound Club, gold rarity with Barok as tonal patron: a massive mountain peak "
        "fused with a barbell so heavy that the bar visibly bows; imply one million pounds "
        "through impossible mass and scale, with no literal digits or lettering"
    ),
    "Badge_chamber_resident": (
        "Chamber Resident, gold rarity with Nyra as tonal patron: a laurel-wreathed flame with "
        "EXACTLY TWELVE separate, countable thick tick marks arranged at equal spacing in one "
        "compact inner halo, symbolizing twelve unbroken weeks; do not substitute laurel leaves "
        "for the twelve ticks, and keep every tick bold enough to survive thumbnail size"
    ),
    "Badge_serial_achiever": (
        "Serial Achiever, gold rarity with Torren as tonal patron: a compact stack of ten struck "
        "target-rings, with the top target crowned, symbolizing ten goals hit"
    ),
    "Badge_recovery_protocol": (
        "Recovery Protocol, gold rarity with Luma as tonal patron: a crescent moon cradling a "
        "rising power-arc, calm and restorative while still strong"
    ),
    "Badge_reforged": (
        "Reforged, gold rarity with Zyn as tonal patron: a cracked shield-like emblem re-fused "
        "by one vivid molten-gold kintsugi seam, symbolizing a comeback after a long gap"
    ),
    "Badge_scanner_breaker": (
        "Scanner-Breaker, LEGENDARY rarity with Vego as tonal patron: a scouter-like monocle "
        "lens cracking apart as light floods through, with an overloaded gauge implying a "
        "beyond-nine-thousand reading without literal digits; give the contained lens silhouette "
        "the richest prismatic-edged internal heraldic frame of the set, but no outer app-icon "
        "frame"
    ),
}

# Round-two ladder expansion. Keep this separate so `badges2` can regenerate just the new
# work while `badges` and `sigils` continue to address the complete family.
NEW_BADGE_PROMPTS = {
    "Badge_steady_flame": (
        "Steady Flame, bronze rarity with Nyra as tonal patron: two equal, simple flames "
        "burning steadily side by side, balanced and calm, symbolizing a four-week streak"
    ),
    "Badge_unbroken_year": (
        "Unbroken Year, LEGENDARY rarity with Nyra as tonal patron: one eternal central flame "
        "encircled by a complete year-wheel of EXACTLY FIFTY-TWO distinct radial tick marks; "
        "use a contained prismatic edge accent on the year-wheel, and keep the flame and wheel "
        "as a single bold silhouette at thumbnail size"
    ),
    "Badge_twenty_ton_day": (
        "Twenty-Ton Day, silver rarity with Barok as tonal patron: a massive mountain pressing "
        "down onto the center of a visibly bowing scale-beam; use restrained brushed-steel and "
        "silver internal relief cues, never an outer app-icon frame"
    ),
    "Badge_ten_million": (
        "Ten Million, LEGENDARY rarity with Barok as tonal patron: a compact faceless titan-"
        "atlas pictogram hoisting one enormous bowed barbell overhead, with a small planet "
        "suspended from each end like impossible weights; render it as one thick heraldic "
        "symbol, not a character scene, with a contained prismatic edge accent"
    ),
    "Badge_triple_threat": (
        "Triple Threat, silver rarity with Vego as tonal patron: three thick horizontal "
        "ceiling-bars stacked vertically, each cleanly shattered through its center by one "
        "shared rising arrow; use restrained brushed-steel and silver internal relief cues"
    ),
    "Badge_perfect_form": (
        "Perfect Form, gold rarity with Vego as tonal patron: a flawless symmetrical crest "
        "with mirrored wings and a precise central axis, polished, perfectly balanced, "
        "uncracked, and mirror-clean"
    ),
    "Badge_dawn_patrol": (
        "Dawn Patrol, bronze rarity with Gosi as tonal patron: one simple sunrise cresting "
        "over two crossed dumbbells, with broad rays and a compact horizon"
    ),
    "Badge_midnight_oil": (
        "Midnight Oil, bronze rarity with Zyn as tonal patron: one lit oil lamp or compact "
        "torch burning behind a slim crescent moon, with the flame clearly visible"
    ),
    "Badge_full_arsenal": (
        "Full Arsenal, gold rarity with Gosi as tonal patron: a compact radiating fan of four "
        "unmistakable gym implement silhouettes — straight barbell, dumbbell, cable line with "
        "pulley, and single-grip machine handle — unified at their bases like one heraldic arsenal"
    ),
    "Badge_in_the_zone": (
        "In the Zone, gold rarity with Barok as tonal patron: a single bold target with all "
        "concentric rings visibly energized and glowing, its bullseye the hottest molten-gold "
        "point; keep every ring thick and readable at forty pixels"
    ),
    "Badge_rival_slayer": (
        "Rival Slayer, gold rarity with Vego as tonal patron: one decisive molten-gold blade "
        "cleaving through a shattered near-black four-point rival star; the broken star may "
        "hold ONE extremely faint crimson (#FF453A) ember as Vexeth flavor, but gold remains "
        "overwhelmingly dominant and crimson never becomes a glow or rim"
    ),
    "Badge_singularity_witness": (
        "Singularity Witnessed, LEGENDARY rarity with the system as tonal patron: an awe-"
        "inspiring gold-white event-horizon ring with a bright asymmetric accretion sweep "
        "collapsing around a near-black center; use a contained prismatic and near-white edge "
        "accent, expressing wonder rather than menace"
    ),
}
BADGE_PROMPTS.update(NEW_BADGE_PROMPTS)

# Round-three: the RELATIVE-THRESHOLD catalog (31 badges, see
# docs/feature-plans-2026-07.md Plan 4). Fifteen brand-new sigils plus six regenerations
# whose criteria or rarity moved far enough that the shipped art now lies about the badge.
# Kept separate so `badges3` regenerates only this wave.
#
# RARITY CUE CONTRACT (matches the shipped set, do not drift):
#   bronze     -> no frame language at all
#   silver     -> "restrained brushed-steel and silver internal relief cues"
#   gold       -> plain molten gold, no extra frame language
#   LEGENDARY  -> "contained prismatic edge accent"
# Every prompt must survive 40x40 px, carry no digits or lettering, and never request an
# outer app-icon frame. Exact counts ("EXACTLY FIVE") are load-bearing — the model drops
# them otherwise, and several of these badges ARE their count.
BADGE_PROMPTS_V3 = {
    # --- Vego ---------------------------------------------------------------
    "Badge_power_to_weight": (
        "Power-to-Weight, gold rarity with Vego as tonal patron: a heraldic balance-scale "
        "whose left pan holds one small faceless standing human pictogram and whose right "
        "pan holds a towering stack of weight plates, the small human side driving decisively "
        "DOWNWARD while the huge plate side lifts, symbolizing strength far exceeding one's "
        "own bodyweight"
    ),
    # --- Barok --------------------------------------------------------------
    "Badge_heavy_day": (
        "Heavy Day, bronze rarity with Barok as tonal patron: one thick barbell bowing under "
        "load, resting across a single sharp summit peak topped by a small triangular "
        "record-flag, symbolizing the heaviest single session ever logged"
    ),
    "Badge_peak_week": (
        "Peak Week, silver rarity with Barok as tonal patron: EXACTLY SEVEN thick vertical "
        "column-bars in a row, where the central column towers far above the rest and is "
        "crowned by a small chevron, symbolizing one week far above the usual; use restrained "
        "brushed-steel and silver internal relief cues, never an outer app-icon frame"
    ),
    "Badge_atlas_month": (
        "Atlas Month, LEGENDARY rarity with Barok as tonal patron: a compact faceless titan "
        "pictogram bracing beneath and hoisting one complete circular ring built from EXACTLY "
        "TWENTY-EIGHT distinct thick segments, every segment intact and evenly struck, "
        "symbolizing the heaviest twenty-eight days ever carried without a single muscle "
        "pushed past its limit; render as one thick heraldic symbol rather than a character "
        "scene, with a contained prismatic edge accent"
    ),
    # --- Torren -------------------------------------------------------------
    "Badge_goal_getter": (
        "Goal Getter, bronze rarity with Torren as tonal patron: one simple target disc with a "
        "single thick arrow struck dead center, clean and decisive, symbolizing a first goal "
        "completed"
    ),
    "Badge_marksman": (
        "Marksman, silver rarity with Torren as tonal patron: one arrow driven through the "
        "bullseye of a target whose center is a thick horizontal ceiling-bar, now cleanly split "
        "by the arrowhead, fusing a called shot with a broken record; use restrained "
        "brushed-steel and silver internal relief cues, never an outer app-icon frame"
    ),
    "Badge_called_shot": (
        "Called Shot, LEGENDARY rarity with Torren as tonal patron: a compact fan of EXACTLY "
        "FIVE arrows, each buried dead center in its own small target disc, the five targets "
        "arranged in one tight heraldic arc, symbolizing five records predicted in advance and "
        "every one struck; use a contained prismatic edge accent"
    ),
    # --- Luma ---------------------------------------------------------------
    "Badge_surge_rider": (
        "Surge Rider, bronze rarity with Luma as tonal patron: one bold cresting energy-wave "
        "rising out of a small resting crescent at its base, symbolizing power gathered during "
        "a rest day and released on return"
    ),
    "Badge_deload_discipline": (
        "Deload Discipline, silver rarity with Luma as tonal patron: EXACTLY FIVE thick "
        "column-bars where the middle column drops deliberately short and the columns after it "
        "return to full height, with a small crescent resting above the short column, "
        "symbolizing a planned deload set between hard blocks; use restrained brushed-steel "
        "and silver internal relief cues, never an outer app-icon frame"
    ),
    "Badge_rested_edge": (
        "The Rested Edge, LEGENDARY rarity with Luma as tonal patron: one keen upward "
        "blade-edge being honed against a crescent moon curving beneath it like a whetstone, "
        "with EXACTLY SIX small struck sparks spaced along the edge, symbolizing every training "
        "area sharpened to a breakthrough through rest; use a contained prismatic and near-white "
        "edge accent"
    ),
    # --- Gosi ---------------------------------------------------------------
    "Badge_bottomless": (
        "Bottomless, LEGENDARY rarity with Gosi as tonal patron: a circular well-mouth seen "
        "from directly above, its concentric rings descending endlessly into radiant depth, "
        "ringed at the rim by a crown of many small distinct gym-implement silhouettes, "
        "symbolizing a well of mastery that never runs dry; use a contained prismatic edge accent"
    ),
    # --- Zyn ----------------------------------------------------------------
    "Badge_bounce_back": (
        "Bounce Back, bronze rarity with Zyn as tonal patron: one thick arrow tracing a sharp V "
        "— plunging down, then rebounding higher than where it began — with a small spark struck "
        "at the turning point, symbolizing an immediate answer to one missed week"
    ),
    "Badge_momentum": (
        "Momentum, silver rarity with Zyn as tonal patron: EXACTLY FIVE stacked chevrons "
        "ascending left to right in a rising staircase, each slightly larger and brighter than "
        "the last, symbolizing five consecutive sessions all moving forward; use restrained "
        "brushed-steel and silver internal relief cues, never an outer app-icon frame"
    ),
    "Badge_second_wind": (
        "Second Wind, gold rarity with Zyn as tonal patron: a rising power-curve that dips below "
        "a thin horizontal high-water line and then climbs back up through and above it, with a "
        "flame reigniting exactly at the crossing point, symbolizing a slump reclaimed"
    ),
    "Badge_phoenix": (
        "Phoenix, LEGENDARY rarity with Zyn as tonal patron: one heraldic phoenix rising with "
        "wings spread from a compact bed of embers, its upward sweep breaking cleanly through a "
        "thin horizontal former-peak line above it, symbolizing a deep fall answered by "
        "surpassing the old summit; use a contained prismatic edge accent"
    ),

    # === REGENERATIONS: shipped art now contradicts the badge ================
    "Badge_chamber_resident": (
        "Chamber Resident, gold rarity with Nyra as tonal patron: a compact ring of EXACTLY "
        "SEVEN segments with every single segment fully lit, and one flawless flame at the "
        "ring's center, symbolizing one complete week in which every session moved forward; "
        "this REPLACES the earlier twelve-tick streak design"
    ),
    "Badge_unbroken_year": (
        "Eternal Flame, LEGENDARY rarity with Nyra as tonal patron: one eternal central flame "
        "set inside a protective shield outline, encircled by a half-year wheel of EXACTLY "
        "TWENTY-SIX distinct radial tick marks; keep flame, shield and wheel reading as a "
        "single bold silhouette at thumbnail size, with a contained prismatic edge accent; this "
        "REPLACES the earlier fifty-two-tick year-wheel"
    ),
    "Badge_steady_flame": (
        "Steady Flame, silver rarity with Nyra as tonal patron: EXACTLY FOUR equal simple flames "
        "burning steadily in a row, balanced and calm, symbolizing four unbroken on-plan weeks; "
        "use restrained brushed-steel and silver internal relief cues, never an outer app-icon "
        "frame; this REPLACES the earlier two-flame bronze design"
    ),
    "Badge_scanner_breaker": (
        "Scanner-Breaker, gold rarity with Vego as tonal patron: a scouter-like monocle lens "
        "cracking apart as light floods through, with an overloaded gauge implying a "
        "beyond-nine-thousand reading without literal digits; keep the lens silhouette bold and "
        "contained with NO prismatic accent and no outer app-icon frame; this REPLACES the "
        "earlier legendary-framed design now that the badge is gold"
    ),
    "Badge_perfect_form": (
        "Perfect Form, silver rarity with Gosi as tonal patron: a flawless symmetrical crest "
        "with mirrored wings and a precise central axis, polished, perfectly balanced, uncracked "
        "and mirror-clean; use restrained brushed-steel and silver internal relief cues; this "
        "REPLACES the earlier gold design now that the badge is a Gosi silver"
    ),
    "Badge_singularity_witness": (
        "Singularity Witnessed, LEGENDARY rarity with Vego as tonal patron: a collapsing "
        "gold-white event-horizon ring with one brilliant new star igniting at its center and "
        "breaking outward through the ring, symbolizing a rival driven past his final form and "
        "reborn; use a contained prismatic and near-white edge accent, expressing triumph and "
        "awe rather than menace; this REPLACES the earlier passive event-horizon design"
    ),
}
BADGE_PROMPTS.update(BADGE_PROMPTS_V3)

# Tab glyphs are generated on chroma green first, then converted to alpha with the imagegen
# skill's remove_chroma_key.py helper. The generator intentionally outputs the keyed source.
TAB_TEMPLATE_BASE = (
    "Use case: logo-brand. Asset type: iOS tab-bar template source, designed for export at "
    "about 120x120 pixels and display at 24–28 points. Create ONE centered SF-symbol-grade "
    "glyph in PURE FLAT WHITE (#FFFFFF) on a perfectly flat, solid #00FF00 chroma-key "
    "background for later background removal. The background is one uniform green color "
    "touching all four edges, with no shadows, gradients, texture, reflections, floor plane, "
    "glow, aura, antialias-color fringe, or lighting variation. The glyph uses ONLY pure "
    "white; never paint #00FF00 as part of the glyph, though intentional hollow counters may "
    "reveal the uniform keyed background. Do not use gold, cyan, gray, black, or any other "
    "glyph color. Crisp closed silhouette, generous even padding, optically centered, single "
    "consistent stroke weight, and instantly legible at 24 points. No text, watermark, "
    "badge disc, bounding-box frame, decorative background, or extra symbol. The glyph is: "
)

TAB_PROMPTS = {
    "Tab_home_outline": (
        "Home outline: a minimal chamber portal-arch — one rounded-top doorway outline with "
        "two straight vertical sides and a short flat threshold, hollow center, no fill"
    ),
    "Tab_home_fill": (
        "Home selected fill: the same minimal rounded-top chamber portal or doorway as one "
        "solid white silhouette with no interior detail"
    ),
    "Tab_train_outline": (
        "Train outline: one clean horizontal barbell, a thin straight bar with one outlined "
        "rectangular weight plate at each end, perfectly symmetrical"
    ),
    "Tab_train_fill": (
        "Train selected fill: the same clean horizontal barbell with one solid white weight "
        "plate at each end and a solid straight connecting bar, perfectly symmetrical"
    ),
    "Tab_progress_outline": (
        "Progress outline: one rising telemetry polyline sweeping from lower-left to a clear "
        "peak at upper-right, with a minimal open L-shaped baseline implying a chart frame"
    ),
    "Tab_progress_fill": (
        "Progress selected fill: the same rising telemetry path as a thicker solid white "
        "zigzag stroke ending in a compact upper-right peak, above a solid L-shaped baseline"
    ),
    "Tab_power_outline": (
        "Power outline: one simple symmetrical four-point ki-star or power spark, rendered as "
        "a bold white contour with a small hollow diamond center"
    ),
    "Tab_power_fill": (
        "Power selected fill: the same simple symmetrical four-point ki-star or power spark "
        "as one solid white silhouette with no interior detail"
    ),
}

REALM_BASE = (
    "Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile "
    "app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast "
    "atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a "
    "cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still "
    "usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, "
    "low-contrast, and substantially darker than the focal region so overlaid white text stays "
    "legible; place the strongest light and environmental detail away from the upper-left. "
    "Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, "
    "characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: "
)

REALM_PROMPTS = {
    "Realm_abyss": (
        "The Abyss — a deep silent trench of near-black water pierced by sparse electric-cyan "
        "(#64D2FF) bioluminescent currents and slow drifting motes; cyan is the single dominant "
        "accent over near-total dark, evoking night training, focus, and the quiet deep"
    ),
    "Realm_frostforge": (
        "Frostforge — a vast glacial cavern of pale blue ice and monumental frozen anvils, "
        "cold cyan-white shafts of light and suspended frost; pale ice-blue is the dominant "
        "hue, severe and disciplined, with no warm fire or amber"
    ),
    "Realm_verdant": (
        "Verdant Ruin — a broken ancient temple reclaimed by emerald bioluminescent vines, "
        "jade mist threading through fractured stone, and deep green layered shadows; emerald "
        "and jade are the unmistakable dominant hues, expressing variety and growth"
    ),
    "Realm_barrens": (
        "Dust Barrens — a cracked ochre desert beneath a bruised amber sky, wind-driven dust "
        "crossing the middle distance, and one lone monolith far on the horizon; ochre and "
        "muted amber dominate, evoking a plateau, grind, and dogged work"
    ),
    "Realm_obsidian": (
        "Obsidian Sanctum — a severe monolithic hall carved from black volcanic glass, with "
        "razor facets caught by only thin violet edge-light and nearly total darkness; black "
        "and restrained violet dominate, elite and endgame, with no warm ember glow"
    ),
}

FORM_PROMPTS = {
    "Form_base": "BASE: a single dim ember, mostly dark, expressing potential not yet lit",
    "Form_kindled": "KINDLED: that ember caught into a small, steady molten-gold flame",
    "Form_ascendant": (
        "ASCENDANT: a rising winged flame-crest with a vivid electric-cyan core, broader and "
        "more energized than KINDLED"
    ),
    "Form_radiant": (
        "RADIANT: a blazing molten-gold sunburst sigil at full corona, the brightest nine-"
        "thousand rung; imply overwhelming power without any digits or lettering"
    ),
    "Form_zenith": (
        "ZENITH: a white-gold star collapsing inward to one brilliant near-white point, beyond "
        "radiant; preserve a thin cyan edge and the near-black full-bleed background"
    ),
}

SIGIL_PROMPTS = {}
SIGIL_PROMPTS.update(BADGE_PROMPTS)
SIGIL_PROMPTS.update(FORM_PROMPTS)

ASSET_PROMPTS = {}
ASSET_PROMPTS.update(SCENES)
ASSET_PROMPTS.update(SIGIL_PROMPTS)
ASSET_PROMPTS.update(TAB_PROMPTS)
ASSET_PROMPTS.update(REALM_PROMPTS)

FORGE_WARRIOR_TAIL = (
    "KEY LIGHTING: ONLY the anvil and the molten sparks erupting from its strike point blaze "
    "gold (#FFD60A). The warrior's fist, arm, and body remain matte near-black with ONLY the "
    "electric-cyan (#64D2FF) rim and cyan-white aura; gold never leaks onto the warrior. "
)

def build_prompt(key, scene):
    if key in TAB_PROMPTS:
        return TAB_TEMPLATE_BASE + scene + "."
    if key in REALM_PROMPTS:
        return REALM_BASE + scene + "."
    if key in SIGIL_PROMPTS:
        return SIGIL_BASE + scene + "."
    if key == "forge":
        return FORGE_BASE + "The forge emblem is: " + scene + "."
    comp = POSE_OVERRIDE.get(key) or REGION_CROP[REGION.get(key, "full")]
    if key == "muscle_other":
        return STYLE_BASE + comp + FORGE_WARRIOR_TAIL + EQUIP_FORGE + TAIL_END + scene + "."
    if key in BODYWEIGHT_SUPPORT:
        equip = EQUIP_BODYWEIGHT_SUPPORT
    else:
        equip = EQUIP_BODYWEIGHT if key in BODYWEIGHT else EQUIP_WEIGHTED
    return STYLE_BASE + comp + STYLE_TAIL + equip + TAIL_END + scene + "."

def generate(key, scene, api, retries=3):
    prompt = build_prompt(key, scene)
    generation_config = {"responseModalities": ["IMAGE"]}
    # Ask the model for the correct source aspect. Pixel normalization/export remains a
    # separate packaging step: realms target 1206x2622; icons and glyphs remain square.
    generation_config["responseFormat"] = {
        "image": {"aspectRatio": "9:16" if key in REALM_PROMPTS else "1:1"}
    }
    body = json.dumps({
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": generation_config,
    }).encode()
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:generateContent"
    for attempt in range(retries):
        req = urllib.request.Request(url, data=body, headers={
            "Content-Type": "application/json", "x-goog-api-key": api})
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                data = json.load(resp)
            for part in data["candidates"][0]["content"]["parts"]:
                blob = part.get("inlineData") or part.get("inline_data")
                if blob:
                    raw = base64.b64decode(blob["data"])
                    open(os.path.join(OUT, f"{key}.png"), "wb").write(raw)
                    return True
            print(f"  {key}: no image part in response", flush=True)
        except urllib.error.HTTPError as e:
            msg = e.read()[:200]
            print(f"  {key}: HTTP {e.code} {msg}", flush=True)
            if e.code == 429:
                time.sleep(20 * (attempt + 1))
                continue
        except Exception as e:  # noqa
            print(f"  {key}: {e}", flush=True)
        time.sleep(3)
    return False

def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "all"
    if mode == "probe":
        keys = ["muscle_quadriceps", "Badge_scanner_breaker", "Form_radiant"]
    elif mode == "round2-probe":
        keys = ["Badge_singularity_witness", "Badge_in_the_zone", "Realm_abyss"]
    elif mode == "badge2-probe":
        keys = ["Badge_singularity_witness", "Badge_in_the_zone"]
    elif mode == "realm2-probe":
        keys = ["Realm_abyss"]
    elif mode == "only":
        keys = sys.argv[2:]
        if not keys:
            sys.exit("usage: gen_exercise_art.py only <key> [<key> ...]")
    elif mode == "batch1":
        keys = ["muscle_quadriceps", "muscle_hamstrings", "muscle_glutes", "muscle_calves"]
    elif mode == "muscle-regens":
        keys = ["muscle_quadriceps", "muscle_hamstrings", "muscle_calves"]
    elif mode == "badges":
        keys = list(BADGE_PROMPTS)
    elif mode == "badges2":
        keys = list(NEW_BADGE_PROMPTS)
    elif mode == "badges3":
        keys = list(BADGE_PROMPTS_V3)
    elif mode == "badge3-probe":
        # One per rarity + one regen: eyeball the cue contract before spending the wave.
        keys = ["Badge_heavy_day", "Badge_momentum", "Badge_power_to_weight",
                "Badge_phoenix", "Badge_scanner_breaker"]
    elif mode == "forms":
        keys = list(FORM_PROMPTS)
    elif mode == "sigils":
        keys = list(SIGIL_PROMPTS)
    elif mode == "tabs":
        keys = list(TAB_PROMPTS)
    elif mode == "realms":
        keys = list(REALM_PROMPTS)
    elif mode == "all":
        keys = [
            key for key in ASSET_PROMPTS
            if not os.path.exists(os.path.join(OUT, f"{key}.png"))
        ]
    else:
        sys.exit(
            f"unknown mode {mode!r}; expected probe, round2-probe, badge2-probe, "
            "badge3-probe, realm2-probe, all, batch1, muscle-regens, badges, badges2, "
            "badges3, forms, sigils, tabs, realms, or only <key> ..."
        )

    unknown = [key for key in keys if key not in ASSET_PROMPTS]
    if unknown:
        sys.exit("unknown asset key(s): " + ", ".join(unknown))

    api = api_key()
    print(f"generating {len(keys)} assets with {MODEL}")
    ok = fail = 0
    for i, key in enumerate(keys):
        good = generate(key, ASSET_PROMPTS[key], api)
        ok += good; fail += (not good)
        print(f"[{i+1}/{len(keys)}] {key}: {'ok' if good else 'FAILED'}", flush=True)
        time.sleep(1.2)   # be polite to rate limits
    print(f"done: {ok} ok, {fail} failed")

if __name__ == "__main__":
    main()
