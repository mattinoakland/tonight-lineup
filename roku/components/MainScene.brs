sub init()
    m.list = m.top.findNode("list")
    m.subLabel = m.top.findNode("sub")
    m.empty = m.top.findNode("empty")
    m.toast = m.top.findNode("toast")
    m.toastBg = m.top.findNode("toastBg")
    h = CreateObject("roSGNode", "Font")
    h.uri = "font:BoldSystemFontFile"
    h.size = 60
    m.top.findNode("heading").font = h
    m.top.backgroundURI = ""
    m.top.backgroundColor = "0x121212FF"
    m.lastFocus = 0
    m.list.observeField("itemFocused", "onItemFocused")
    m.flat = []
    m.list.observeField("itemSelected", "onSelect")
    m.toastTimer = CreateObject("roSGNode", "Timer")
    m.toastTimer.duration = 3
    m.toastTimer.observeField("fire", "hideToast")
    m.refreshTimer = CreateObject("roSGNode", "Timer")
    m.refreshTimer.duration = 900
    m.refreshTimer.repeat = true
    m.refreshTimer.observeField("fire", "loadFeed")
    m.refreshTimer.control = "start"
    loadFeed()
end sub

sub loadFeed()
    m.feedTask = CreateObject("roSGNode", "FeedTask")
    m.feedTask.observeField("result", "onFeed")
    m.feedTask.observeField("error", "onFeedError")
    m.feedTask.control = "run"
end sub

sub onFeedError()
    if m.flat.Count() = 0 then
        m.subLabel.text = m.feedTask.error
        m.empty.text = "Press * on the remote to try again."
        m.empty.visible = true
    else
        showToast("Couldn't refresh. Showing the last list.")
    end if
end sub

sub onFeed()
    data = m.feedTask.result
    root = CreateObject("roSGNode", "ContentNode")
    m.flat = []
    newCount = 0
    showCount = 0
    for each sec in data.sections
        if sec.items <> invalid and sec.items.Count() > 0 then
            h = root.CreateChild("ContentNode")
            h.addFields({ isHeader: true })
            h.title = str0(sec.title)
            m.flat.Push(h)
            for each it in sec.items
                n = root.CreateChild("ContentNode")
                n.addFields({
                    isHeader: false,
                    appName: str0(it.appName), appColor: str0(it.color), channelId: str0(it.channelId),
                    contentId: str0(it.contentId), mediaType: str0(it.mediaType), note: str0(it.note),
                    genre: str0(it.genre), status: str0(it.status), statusText: str0(it.statusText), score: str0(it.score)
                })
                n.title = str0(it.t)
                m.flat.Push(n)
                showCount = showCount + 1
            end for
            if sec.key = "now" then newCount = sec.items.Count()
        end if
    end for
    m.list.content = root
    m.lastFocus = 0
    if m.flat.Count() > 1 then m.list.jumpToItem = 1
    updated = ""
    if data.updated <> invalid then updated = "   ·   Updated " + data.updated
    if showCount = 0 then
        m.subLabel.text = "Nothing here yet" + updated
        m.empty.text = "Mark shows as Watching on your phone and they'll show up here."
        m.empty.visible = true
    else
        m.empty.visible = false
        if newCount = 1 then
            m.subLabel.text = "1 show has new episodes" + updated
        else if newCount > 1 then
            m.subLabel.text = newCount.ToStr() + " shows have new episodes" + updated
        else
            m.subLabel.text = "Nothing new tonight on your shows" + updated
        end if
        m.list.setFocus(true)
    end if
end sub

function str0(v) as string
    if v = invalid then return ""
    t = type(v)
    if t = "roString" or t = "String" then return v
    if t = "roInt" or t = "Integer" or t = "roFloat" or t = "Float" or t = "Double" or t = "roDouble" or t = "LongInteger" then
        return Int(v).ToStr()
    end if
    return ""
end function

sub onSelect()
    i = m.list.itemSelected
    if i < 0 or i >= m.flat.Count() then return
    n = m.flat[i]
    if n.isHeader then return
    if n.channelId = "" then
        showToast("Open " + n.appName + " to watch " + n.title)
        return
    end if
    showToast("Opening " + n.title + " in " + n.appName + "…")
    m.launchTask = CreateObject("roSGNode", "LaunchTask")
    m.launchTask.target = { channelId: n.channelId, contentId: n.contentId, mediaType: n.mediaType }
    m.launchTask.observeField("done", "onLaunched")
    m.launchName = n.appName
    m.launchTask.control = "run"
end sub

' Keep focus off section headers: step past them in the direction of travel.
sub onItemFocused()
    i = m.list.itemFocused
    if i < 0 or i >= m.flat.Count() then return
    if m.flat[i].isHeader then
        if i >= m.lastFocus and i + 1 < m.flat.Count() then
            m.list.jumpToItem = i + 1
            return
        else if i > 0 then
            m.list.jumpToItem = i - 1
            return
        else if m.flat.Count() > 1 then
            m.list.jumpToItem = 1
            return
        end if
    end if
    m.lastFocus = i
end sub

sub onLaunched()
    if not m.launchTask.ok then
        showToast("Couldn't open " + m.launchName + ". Is it installed?")
    end if
end sub

sub showToast(t as string)
    m.toast.text = t
    m.toast.visible = true
    m.toastBg.visible = true
    m.toastTimer.control = "stop"
    m.toastTimer.control = "start"
end sub

sub hideToast()
    m.toast.visible = false
    m.toastBg.visible = false
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "options" then
        showToast("Refreshing…")
        loadFeed()
        return true
    end if
    return false
end function
