sub init()
    m.bg = m.top.findNode("bg")
    m.bar = m.top.findNode("bar")
    m.score = m.top.findNode("score")
    m.scoreBox = m.top.findNode("scoreBox")
    m.title = m.top.findNode("title")
    m.meta = m.top.findNode("meta")
    m.pill = m.top.findNode("pill")
    m.status = m.top.findNode("status")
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
    m.title.text = c.title
    m.bar.color = c.appColor
    parts = [c.appName]
    if c.note <> invalid and c.note <> "" then parts.Push(c.note)
    if c.genre <> invalid and c.genre <> "" then parts.Push(c.genre)
    m.meta.text = parts.Join("   ·   ")
    lightBox = false
    if c.score = invalid or c.score = "" then
        m.score.text = "New"
        m.scoreBox.color = "#FF5A1F"
    else
        m.score.text = c.score
        lightBox = (Val(c.score) >= 90)
        if lightBox then m.scoreBox.color = "#F2F2F2" else m.scoreBox.color = "#2C2C2C"
    end if
    if lightBox then m.score.color = "#121212" else m.score.color = "#F2F2F2"
    m.status.text = c.statusText
    if c.status = "now" then
        m.pill.color = "#FF5A1F"
        m.status.color = "#FFFFFF"
    else if c.status = "soon" then
        m.pill.color = "#3A2E10"
        m.status.color = "#F2B740"
    else if c.status = "done" then
        m.pill.color = "#123323"
        m.status.color = "#3FD18A"
    else
        m.pill.color = "#262626"
        m.status.color = "#A8A8A8"
    end if
end sub

sub onFocus()
    if m.top.focusPercent > 0.5 then
        m.bg.color = "#3A3A3A"
    else
        m.bg.color = "#1E1E1E"
    end if
end sub
