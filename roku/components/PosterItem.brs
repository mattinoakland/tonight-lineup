sub init()
    m.ring = m.top.findNode("ring")
    m.art = m.top.findNode("art")
    m.dim = m.top.findNode("dim")
    m.phTitle = m.top.findNode("phTitle")
    m.newBg = m.top.findNode("newBg")
    m.newTag = m.top.findNode("newTag")
    m.onBg = m.top.findNode("onBg")
    m.onTag = m.top.findNode("onTag")
    m.phTitle.font = mkFont("font:BoldSystemFontFile", 28)
    m.newTag.font = mkFont("font:BoldSystemFontFile", 20)
    m.onTag.font = mkFont("font:BoldSystemFontFile", 22)
end sub

function mkFont(uri as string, size as integer) as object
    f = CreateObject("roSGNode", "Font")
    f.uri = uri
    f.size = size
    return f
end function

sub onContent()
    c = m.top.itemContent
    if c = invalid then return
    ' The title shows on the grey card until (or unless) the poster loads over it.
    m.phTitle.text = c.title
    m.art.uri = c.poster
    m.newBg.visible = (c.status = "now")
    m.newTag.visible = m.newBg.visible
    m.onBg.visible = (c.watching = true)
    m.onTag.visible = m.onBg.visible
    onFocus()
end sub

' The focused poster gets an orange ring; the others in the focused row dim slightly.
sub onFocus()
    focused = (m.top.focusPercent > 0.5 and m.top.rowHasFocus and m.top.rowListHasFocus)
    m.ring.visible = focused
    m.dim.visible = not focused and m.top.rowListHasFocus
end sub
