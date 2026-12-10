import json,sys
sys.path.insert(0,'/home/claude/ui/all')
ROWS = {
 "A": "1 · Start & sign in",
 "B": "2 · Browse homes",
 "C": "3 · Priorities & lifestyle questions",
 "D": "4 · Guided search: every question",
 "E": "5 · Interest, chat & visits",
 "F": "6 · Roommates (no icon buttons)",
 "G": "7 · Likes, saved & notifications",
 "H": "8 · Profile, verification & settings",
 "I": "9 · Rent tools",
 "J": "10 · Owners: post & manage",
 "K": "11 · Property partners",
 "L": "12 · PG owners & shared rooms",
}
def build(screens):
    c=json.load(open('/home/claude/ui/start/project/canvas.json'))
    rows=[r for r in ROWS if any(s[0]==r for s in screens)]
    for k,r in enumerate(rows):
        by=6460+k*1210
        c['notes'][f'row{r}']={"x":0,"y":by-230,"text":ROWS[r],"kind":"title1","maxW":3700}
        items=[s for s in screens if s[0]==r]
        for i,(_,f,t,_) in enumerate(items):
            c['boards'][f]={"x":i*470,"y":by,"w":390,"h":844,"title":t,"is_interactive":True}
            if f not in c['order']: c['order'].append(f)
    c['boards']['UIKit.dc.html']={"x":0,"y":3960,"w":1280,"h":2200,"title":"UI kit · clean white","is_interactive":True}
    if 'UIKit.dc.html' not in c['order']: c['order'].append('UIKit.dc.html')
    c['notes']['rowKIT']={"x":0,"y":3730,"text":"UI kit","kind":"title1","maxW":3700}
    c['notes']['allnote']={"x":-360,"y":3960,"w":300,"fill":"orange","text":"Every screen in the app, redrawn with the clean white UI kit (from your Behance reference), in Homizi orange and ink.\n\nNo round icon buttons on listing or roommate cards: cards open on tap, and roommates use swipe plus text buttons.\n\nTap buttons and links inside a phone to follow a flow."}
    return c
