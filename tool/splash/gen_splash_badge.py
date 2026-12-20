# Buat lencana splash Hudhud dari maskot midday.png (jalankan dari root repo):
#   python3 tool/splash/gen_splash_badge.py && fvm dart run flutter_native_splash:create
from PIL import Image, ImageDraw
SRC='assets/img/hudhud/midday.png'
OUT='assets/img/splash/'
WHITE=(255,255,255,255); OUTLINE=(0xDD,0xC0,0xB9,255)
S=4  # supersample
def mascot(box):
    m=Image.open(SRC).convert('RGBA')
    m=m.crop(m.getbbox())
    r=min(box/m.width, box/m.height)
    return m.resize((round(m.width*r),round(m.height*r)),Image.LANCZOS)
def badge(canvas, circle, ring=True, mascot_box=None):
    # circle diameter in px inside canvas, at 1x final px
    big=Image.new('RGBA',(canvas*S,canvas*S),(0,0,0,0))
    d=ImageDraw.Draw(big)
    c=canvas*S/2; R=circle*S/2
    if ring:
        d.ellipse([c-R,c-R,c+R,c+R],fill=OUTLINE)
        w=2/160*circle*S  # 2dp at 160dp circle
        d.ellipse([c-R+w,c-R+w,c+R-w,c+R-w],fill=WHITE)
    img=big.resize((canvas,canvas),Image.LANCZOS)
    mb=mascot_box or round(circle*0.72)
    m=mascot(mb)
    img.alpha_composite(m,((canvas-m.width)//2,(canvas-m.height)//2+round(circle*0.01)))
    return img
# pre-Android-12 + iOS + web: 160dp badge at 4x => 640px
badge(640,640).save(OUT+'splash_badge.png')
# Android 12: 240dp canvas @4x = 960, mask circle 160dp = 640; bg white from icon_background_color
badge(960,636).save(OUT+'splash_android12.png')
