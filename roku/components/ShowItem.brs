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
    m.btn = m.top.findNode("btn")
    m.btnBg = m.top.findNode("btnBg")
    m.row = m.top.findNode("row")
    m.header = m.top.findNode("header")
    m.isHeader = false
    m.c = invalid
    m.rank.font = mkFont("font:BoldSystemFontFile", 20)
    m.header.font = mkFont("font:BoldSystemFontFile", 36)
    m.title.font = mkFont("font:BoldSystemFontFile", 40)
    m.score.font = mkFont("font:BoldSystemFontFile", 34)
    m.meta.font = mkFont("font:SystemFontFile", 28)
    m.status.font = mkFont("font:BoldSystemFontFile", 24)
    m.btn.font = mkFont("font:BoldSystemFontFile", 28)
end sub

function mkFont(uri as string, size as integer) as object
    f = CreateObject("roSGNode", "Font")
    f.uri = uri
    f.size = size
    return f
end function

sub onContent()
    ' Rows are recycled: stop listening to the previous show's button state.
    if m.c <> invalid then m.c.unobserveField("btnFocus")
    c = m.top.itemContent
    m.c = c
    if c = invalid then return
    m.isHeader = (c.isHeader = true)
    m.header.visible = m.isHeader
    m.row.visible = not m.isHeader
    if m.isHeader then
        m.header.text = c.title
        return
    end if
    c.observeField("btnFocus", "onBtn")
    m.title.text = c.title
    m.bar.color = c.appColor
    parts = [c.appName]
    if c.note <> "" then parts.Push(c.note)
    if c.genre <> "" then parts.Push(c.genre)
    if c.onList = true then parts.Push("On your list")
    if c.liked = true then parts.Push("Liked")
    if c.rank <> "" then m.rank.text = "#" + c.rank else m.rank.text = ""
    m.meta.text = parts.Join("   ·   ")
    lightBox = false
    if c.score = "" then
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
    m.btn.text = c.btnText
    m.btn.visible = (c.btnText <> "")
    m.btnBg.visible = m.btn.visible
    ' Without a button, the status tag takes the button's place at the right edge.
    pillX = 1464
    if m.btn.visible then pillX = 1220
    m.pill.translation = [pillX, 38]
    m.status.translation = [pillX, 38]
    ' No tag at all when there's nothing to say (a watched show waiting for its next episode).
    m.pill.visible = (c.statusText <> "")
    m.status.visible = m.pill.visible
    onBtn()
    onFocus()
end sub

' The row's button: grey normally, filled orange when it's what OK will press.
sub onBtn()
    if m.c = invalid or m.isHeader then return
    if m.c.btnFocus = true then
        m.btnBg.color = "0xFF5A1FFF"
        m.btn.color = "0xFFFFFFFF"
    else
        m.btnBg.color = "0x2A2A2AFF"
        m.btn.color = "0xC8C8C8FF"
    end if
end sub

sub onFocus()
    if m.isHeader then return
    if m.top.focusPercent > 0.5 and m.top.listHasFocus then
        m.bg.color = "0x3A3A3AFF"
    else
        m.bg.color = "0x1E1E1EFF"
    end if
end sub
