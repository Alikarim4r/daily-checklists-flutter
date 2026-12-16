#!/usr/bin/env python3
from pathlib import Path
import subprocess, shlex
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "marketing" / "video" / "sources"
BUILD = ROOT / "marketing" / "video" / "build"
OUT = ROOT / "web_portal" / "media"
BUILD.mkdir(parents=True, exist_ok=True)
OUT.mkdir(parents=True, exist_ok=True)

W, H, FPS = 1920, 1080, 30
FONT = "/System/Library/Fonts/Supplemental/Arial.ttf"
FONT_BOLD = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
BG_TOP = (5, 18, 31)
BG_BOTTOM = (10, 33, 53)
WHITE = (245, 249, 252)
MUTED = (181, 200, 216)
ACCENT = (102, 217, 239)
PANEL = (12, 40, 63)

def run(args):
    print("+", " ".join(shlex.quote(str(x)) for x in args))
    subprocess.run([str(x) for x in args], check=True)

def font(size, bold=False):
    return ImageFont.truetype(FONT_BOLD if bold else FONT, size=size)

def gradient():
    img = Image.new("RGB", (W, H), BG_TOP)
    px = img.load()
    for y in range(H):
        t = y/(H-1)
        c = tuple(round(BG_TOP[i]*(1-t)+BG_BOTTOM[i]*t) for i in range(3))
        for x in range(W):
            px[x,y] = c
    return img

def add_brand_mark(img):
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((78, 64, 270, 116), radius=22, fill=(14, 49, 75))
    d.text((174, 90), "DAILY CHECKLISTS", font=font(20, True), fill=WHITE, anchor="mm")
    d.ellipse((292, 82, 306, 96), fill=ACCENT)

def draw_center(img, text, y, size, fill=WHITE, bold=False):
    ImageDraw.Draw(img).text((W//2, y), text, font=font(size, bold), fill=fill, anchor="mm")

def draw_left(img, text, x, y, size, fill=WHITE, bold=False):
    ImageDraw.Draw(img).text((x, y), text, font=font(size, bold), fill=fill, anchor="la")

def rounded_card(source_path, max_w, max_h, radius=34):
    im = Image.open(source_path).convert("RGB")
    im.thumbnail((max_w, max_h), Image.Resampling.LANCZOS)
    mask = Image.new("L", im.size, 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle((0,0,im.width-1,im.height-1), radius=radius, fill=255)
    card = Image.new("RGBA", im.size, (0,0,0,0))
    card.paste(im, (0,0), mask)
    return card

def paste_shadow(base, card, xy):
    x,y = xy
    shadow = Image.new("RGBA", (card.width+80, card.height+80), (0,0,0,0))
    sd = Image.new("L", card.size, 0)
    ImageDraw.Draw(sd).rounded_rectangle((0,0,card.width-1,card.height-1), radius=34, fill=180)
    blur = sd.filter(ImageFilter.GaussianBlur(24))
    shadow.paste((0,0,0,180), (40,40), blur)
    base.paste(shadow, (x-40,y-40), shadow)
    base.paste(card, (x,y), card)

def save_scene(name, img):
    add_brand_mark(img)
    p = BUILD / f"{name}.png"
    img.save(p, quality=95)
    return p

def scene_intro():
    img = gradient()
    draw_center(img, "Daily Checklists", 350, 100, WHITE, True)
    draw_center(img, "Digital Inspection & Checklist Management", 475, 40, MUTED)
    draw_center(img, "Create.  Inspect.  Track.  Report.", 585, 48, ACCENT, True)
    icons = [SRC/"icon_admin.png", SRC/"icon_entry.png", SRC/"icon_viewer.png"]
    xs = [760, 930, 1100]
    for path,x in zip(icons,xs):
        icon = Image.open(path).convert("RGBA")
        icon.thumbnail((110,110), Image.Resampling.LANCZOS)
        img.paste(icon, (x-icon.width//2, 720-icon.height//2), icon)
    return save_scene("01_intro", img)

def scene_problem():
    img = gradient()
    draw_center(img, "One controlled workflow", 315, 78, WHITE, True)
    draw_center(img, "Replace scattered inspection processes with clear operational visibility.", 430, 34, MUTED)
    d = ImageDraw.Draw(img)
    cards = [
        ("Paper & spreadsheets", "Disconnected records"),
        ("Photos & findings", "Scattered evidence"),
        ("Approvals & follow-up", "Hard to track"),
    ]
    x0 = 260
    for i,(a,b) in enumerate(cards):
        x=x0+i*485
        d.rounded_rectangle((x,570,x+410,800), radius=28, fill=PANEL)
        d.text((x+205,640), a, font=font(30,True), fill=WHITE, anchor="mm")
        d.text((x+205,705), b, font=font(24), fill=MUTED, anchor="mm")
        d.text((x+205,760), "→", font=font(38,True), fill=ACCENT, anchor="mm")
    return save_scene("02_problem", img)

def scene_phone(name, image_path, side, title, subtitle, bullets):
    img = gradient()
    card = rounded_card(image_path, 470, 900)
    if side == "left":
        px = 180
        tx = 850
    else:
        px = W-180-card.width
        tx = 160
    py = (H-card.height)//2
    paste_shadow(img, card, (px,py))
    draw_left(img, title, tx, 300, 72, WHITE, True)
    draw_left(img, subtitle, tx, 390, 34, ACCENT, True)
    y=525
    for b in bullets:
        draw_left(img, "•  "+b, tx, y, 34, WHITE)
        y += 78
    return save_scene(name, img)

def scene_view():
    img = gradient()
    draw_center(img, "CheckView — Monitor & Review", 190, 68, WHITE, True)
    draw_center(img, "Inspection results, findings and operational status in one place.", 272, 32, MUTED)
    card = rounded_card(SRC/"checkview.png", 1500, 720)
    paste_shadow(img, card, ((W-card.width)//2, 320))
    return save_scene("05_checkview", img)

def scene_features():
    img = gradient()
    draw_center(img, "Built for real operations", 300, 78, WHITE, True)
    draw_center(img, "From the field to management review.", 405, 34, MUTED)
    d=ImageDraw.Draw(img)
    feats = [
        "Role-based access", "Multilingual workflows", "Evidence capture",
        "Reports & audit trail", "Multi-site visibility", "Offline-ready field work"
    ]
    start_x=315; start_y=565
    for i,f in enumerate(feats):
        row=i//3; col=i%3
        x=start_x+col*500; y=start_y+row*155
        d.rounded_rectangle((x,y,x+420,y+105), radius=24, fill=PANEL)
        d.ellipse((x+30,y+38,x+48,y+56), fill=ACCENT)
        d.text((x+72,y+52), f, font=font(28,True), fill=WHITE, anchor="lm")
    return save_scene("06_capabilities", img)

def scene_sectors():
    img = gradient()
    draw_center(img, "One platform. Many operations.", 290, 76, WHITE, True)
    draw_center(img, "Facilities  •  Cleaning  •  Hospitality", 455, 38, ACCENT, True)
    draw_center(img, "Healthcare  •  Education  •  HSE", 525, 38, ACCENT, True)
    draw_center(img, "Use your own structure — or start from professional checklist templates.", 685, 32, MUTED)
    return save_scene("07_sectors", img)

def scene_cta():
    img = gradient()
    draw_center(img, "Daily Checklists", 360, 92, WHITE, True)
    draw_center(img, "Create. Inspect. Track. Report.", 485, 46, ACCENT, True)
    draw_center(img, "inspection.alielhassan.com", 650, 34, WHITE)
    draw_center(img, "Support@alielhassan.com", 710, 28, MUTED)
    return save_scene("08_cta", img)

frames = [
    (scene_intro(), 8),
    (scene_problem(), 12),
    (scene_phone("03_admin", SRC/"checkadmin.png", "right", "CheckAdmin", "Create & Manage",
                 ["Checklist libraries", "Sites and structure", "Users and permissions"]), 14),
    (scene_phone("04_checkin", SRC/"checkin.png", "left", "CheckIn", "Inspect & Submit",
                 ["Guided field inspections", "Photos and signatures", "Offline-ready workflow"]), 16),
    (scene_view(), 15),
    (scene_features(), 10),
    (scene_sectors(), 9),
    (scene_cta(), 6),
]

scene_videos=[]
for idx,(frame_path,dur) in enumerate(frames,1):
    out=BUILD/f"scene_{idx:02d}.mp4"
    vf=(
        f"scale={W}:{H},"
        "zoompan=z='min(zoom+0.00008,1.012)':"
        "x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:"
        f"s={W}x{H}:fps={FPS},"
        f"fade=t=in:st=0:d=0.45,fade=t=out:st={dur-0.55}:d=0.55,format=yuv420p"
    )
    run(["ffmpeg","-y","-hide_banner","-loglevel","error",
         "-loop","1","-framerate",str(FPS),"-t",str(dur),"-i",frame_path,
         "-vf",vf,"-t",str(dur),"-r",str(FPS),"-c:v","libx264","-crf","18",
         "-preset","medium","-pix_fmt","yuv420p","-an",out])
    scene_videos.append(out)

concat=BUILD/"concat.txt"
concat.write_text("".join(f"file '{p.as_posix()}'\n" for p in scene_videos))
silent=BUILD/"promo_silent.mp4"
run(["ffmpeg","-y","-hide_banner","-loglevel","error","-f","concat","-safe","0",
     "-i",concat,"-c","copy",silent])

narration_text = """Operations should not depend on paper, disconnected spreadsheets, or scattered messages.
Daily Checklists brings the inspection workflow into one controlled platform.
With CheckAdmin, managers create professional checklists, organize sites and locations, and control users and permissions.
With CheckIn, field teams complete guided inspections, capture findings, add photos and signatures, and submit results from the point of work.
The workflow is designed for practical operations, including multilingual teams and offline-ready field activity.
With CheckView, supervisors and managers review inspections, follow findings and overdue items, and see operational status without searching through separate files or chats.
Daily Checklists connects evidence, accountability, and management visibility across the same process.
Use it for facilities management, cleaning, hospitality, healthcare, education, workplace safety, and other inspection-driven operations.
Start with your own checklists, or use professional templates from the library.
Three focused applications. One operational platform.
Daily Checklists. Create. Inspect. Track. Report."""
(BUILD/"narration.txt").write_text(narration_text)
narration=BUILD/"narration.aiff"
run(["say","-v","Samantha","-r","145","-o",narration,narration_text])

final=OUT/"daily-checklists-promo-90s.mp4"
run(["ffmpeg","-y","-hide_banner","-loglevel","error",
     "-i",silent,"-i",narration,
     "-filter_complex","[1:a]loudnorm=I=-16:TP=-1.5:LRA=11,apad=pad_dur=90[a]",
     "-map","0:v:0","-map","[a]","-t","90",
     "-c:v","copy","-c:a","aac","-b:a","160k","-movflags","+faststart",final])

vtt=OUT/"daily-checklists-promo-90s.vtt"
vtt.write_text("""WEBVTT

00:00.000 --> 00:08.000
Daily Checklists — Digital Inspection & Checklist Management. Create. Inspect. Track. Report.

00:08.000 --> 00:20.000
Replace scattered inspection processes with one controlled workflow.

00:20.000 --> 00:34.000
CheckAdmin — create checklists, structure sites, and manage users and permissions.

00:34.000 --> 00:50.000
CheckIn — run guided field inspections, capture evidence, sign and submit.

00:50.000 --> 01:05.000
CheckView — monitor results, findings, overdue items and operational status.

01:05.000 --> 01:15.000
Role-based access, multilingual workflows, evidence, reports and audit trail.

01:15.000 --> 01:24.000
Facilities, cleaning, hospitality, healthcare, education and HSE.

01:24.000 --> 01:30.000
Daily Checklists. Create. Inspect. Track. Report.
""")
print(final)
