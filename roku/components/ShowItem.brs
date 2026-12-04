sub init()
    m.bg = m.top.findNode("bg")
    m.bar = m.top.findNode("bar")
    m.score = m.top.findNode("score")
    m.scoreBox = m.top.findNode("scoreBox")
    m.title = m.top.findNode("title")
    m.meta = m.top.findNode("meta")
    m.pill = m.top.findNode("pill")
    m.status = m.top.findNode("status")
    m.rank = m.top.findNode("rank")
    rf = CreateObject("roSGNode", "Font")
    rf.uri = "font:BoldSystemFontFile"
    rf.size = 20
    m.rank.font = rf
    m.row = m.top.findNode("row")
    m.header = m.top.findNode("header")
    m.isHeader = false
    hf = CreateObject("roSGNode", "Font")
    hf.uri = "font:BoldSystemFontFile"
    hf.size = 36
    m.header.font = hf
    f = CreateObject("roSGNode", "Font")
    f.uri = "font:BoldSystemFontFile"
    f.size = 40
    m.title.font = f
    s = CreateObject("roSGNode", "Font")
    s.uri = "font:BoldSystemFontFile"
    s.size = 34
    m.score.font = s
    mf = CreateObject("roSGNode", "Font")
    mf.uri = "font:SystemFontFile"
    mf.size = 28
    m.meta.font = mf
    sf = CreateObject("roSGNode", "Font")
    sf.uri = "font:BoldSystemFontFile"
    sf.size = 24
    m.status.font = sf
end sub

sub onContent()
    c = m.top.itemContent
    if c = invalid then return
    m.isHeader = (c.isHeader = true)
    m.header.visible = m.isHeader
    m.row.visible = not m.isHeader
    if m.isHeader then
        m.header.text = c.title
        return
    end if
    m.title.text = c.title
    m.bar.color = c.appColor
    parts = [c.appName]
    if c.note <> invalid and c.note <> "" then parts.Push(c.note)
    if c.genre <> invalid and c.genre <> "" then parts.Push(c.genre)
    if c.watching = true then parts.Push("On your list")
    if c.liked = true then parts.Push("Liked")
    if c.rank <> invalid and c.rank <> "" then m.rank.text = "#" + c.rank else m.rank.text = ""
    m.meta.text = parts.Join("   ·   ")
    lightBox = false
    if c.score = invalid or c.score = "" then
        m.score.text = "New"
        m.scoreBox.color = "0xFF5A1FFF"
    else
        m.score.text = c.score
        lightBox = (Val(c.score) >= 90)
        if lightBox then m.scoreBox.color = "0xF2F2F2FF" else m.scoreBox.color = "0x2C2C2CFF"
    end if
    if lightBox then m.score.color = "0x121212FF" else m.score.color = "0xF2F2F2FF"
    m.status.text = c.statusText
    if c.status = "now" then
        m.pill.color = "0xFF5A1FFF"
        m.status.color = "0xFFFFFFFF"
    else if c.status = "soon" then
        m.pill.color = "0x3A2E10FF"
        m.status.color = "0xF2B740FF"
    else if c.status = "done" then
        m.pill.color = "0x123323FF"
        m.status.color = "0x3FD18AFF"
    else
        m.pill.color = "0x262626FF"
        m.status.color = "0xA8A8A8FF"
    end if
end sub

sub onFocus()
    if m.isHeader then return
    if m.top.focusPercent > 0.5 then
        m.bg.color = "0x3A3A3AFF"
    else
        m.bg.color = "0x1E1E1EFF"
    end if
end sub
