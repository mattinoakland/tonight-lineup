sub init()
    m.list = m.top.findNode("list")
    m.subLabel = m.top.findNode("sub")
    m.empty = m.top.findNode("empty")
    m.toast = m.top.findNode("toast")
    m.toastBg = m.top.findNode("toastBg")
    m.details = m.top.findNode("details")
    m.dTitle = m.top.findNode("dTitle")
    m.dBlurb = m.top.findNode("dBlurb")
    m.tabLine = m.top.findNode("tabLine")
    m.tabs = [m.top.findNode("tab0"), m.top.findNode("tab1"), m.top.findNode("tab2"), m.top.findNode("tab3")]
    m.top.findNode("heading").font = mkFont("font:BoldSystemFontFile", 60)
    m.top.findNode("hint").font = mkFont("font:SystemFontFile", 26)
    for each t in m.tabs
        t.font = mkFont("font:BoldSystemFontFile", 40)
    end for
    m.subLabel.font = mkFont("font:SystemFontFile", 30)
    m.dTitle.font = mkFont("font:BoldSystemFontFile", 34)
    m.dBlurb.font = mkFont("font:SystemFontFile", 30)
    m.top.backgroundURI = ""
    m.top.backgroundColor = "0x121212FF"

    m.view = 0
    m.data = invalid
    m.flat = []
    m.lastFocus = 0
    m.list.observeField("itemFocused", "onItemFocused")
    m.list.observeField("itemSelected", "onSelect")
    m.toastTimer = CreateObject("roSGNode", "Timer")
    m.toastTimer.duration = 3
    m.toastTimer.observeField("fire", "hideToast")
    m.refreshTimer = CreateObject("roSGNode", "Timer")
    m.refreshTimer.duration = 900
    m.refreshTimer.repeat = true
    m.refreshTimer.observeField("fire", "loadFeed")
    m.refreshTimer.control = "start"
    updateTabs()
    loadFeed()
end sub

function mkFont(uri as string, size as integer) as object
    f = CreateObject("roSGNode", "Font")
    f.uri = uri
    f.size = size
    return f
end function

sub loadFeed()
    m.feedTask = CreateObject("roSGNode", "FeedTask")
    m.feedTask.observeField("result", "onFeed")
    m.feedTask.observeField("error", "onFeedError")
    m.feedTask.control = "run"
end sub

sub onFeedError()
    if m.data = invalid then
        m.subLabel.text = m.feedTask.error
        m.empty.text = "Press * on the remote to try again."
        m.empty.visible = true
    else
        showToast("Couldn't refresh. Showing the last list.")
    end if
end sub

sub onFeed()
    m.data = m.feedTask.result
    render()
end sub

' The sections for the current view. Older feeds (no "views") carry Discover inside "sections".
function viewSections() as object
    d = m.data
    secs = []
    if d = invalid then return secs
    hasViews = (d.views <> invalid)
    if m.view = 0 then
        for each s in d.sections
            if hasViews or (s.key <> "discover" and s.key <> "picks") then secs.Push(s)
        end for
    else if m.view = 1 then
        if hasViews and d.views.upcoming <> invalid then secs = d.views.upcoming
    else if m.view = 2 then
        if hasViews then
            if d.views.discover <> invalid then secs = d.views.discover
        else
            for each s in d.sections
                if s.key = "discover" then secs.Push(s)
            end for
        end if
    else
        if hasViews and d.views.apps <> invalid then secs = d.views.apps
    end if
    return secs
end function

sub render()
    if m.data = invalid then return
    root = CreateObject("roSGNode", "ContentNode")
    m.flat = []
    newCount = 0
    showCount = 0
    for each sec in viewSections()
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
                    genre: str0(it.genre), status: str0(it.status), statusText: str0(it.statusText), score: str0(it.score),
                    blurb: str0(it.blurb), rank: str0(it.rank), liked: bool0(it.liked), watching: bool0(it.watching)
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
    if m.data.updated <> invalid and m.data.updated <> "" then updated = "   ·   Updated " + m.data.updated
    if m.view = 0 then
        if newCount = 1 then
            m.subLabel.text = "1 of your shows has new episodes" + updated
        else if newCount > 1 then
            m.subLabel.text = newCount.ToStr() + " of your shows have new episodes" + updated
        else if showCount > 0 then
            m.subLabel.text = "Your shows that are ready to watch" + updated
        else
            m.subLabel.text = "Nothing to watch yet" + updated
        end if
    else if m.view = 1 then
        m.subLabel.text = "Your shows that aren't out yet, by release date. They move to Tonight when they arrive." + updated
    else if m.view = 2 then
        m.subLabel.text = "Every show that clears the bar and isn't on your list. New and airing first." + updated
    else
        m.subLabel.text = "Each app's shows that clear the bar, best first." + updated
    end if

    if showCount = 0 then
        m.details.visible = false
        if m.view = 0 then
            m.empty.text = "Shows you mark as Watching on your phone show up here once they're out. Changes reach the TV within the hour."
        else if m.view = 1 then
            m.empty.text = "None of your Watching shows are waiting on new episodes."
        else if m.view = 2 then
            m.empty.text = "You've been through everything here. New picks show up as the list refreshes."
        else
            m.empty.text = "Nothing to show yet. Press * to refresh."
        end if
        m.empty.visible = true
    else
        m.empty.visible = false
        m.list.setFocus(true)
        if m.flat.Count() > 1 then showDetails(m.flat[1])
    end if
end sub

sub updateTabs()
    for i = 0 to m.tabs.Count() - 1
        if i = m.view then m.tabs[i].color = "0xF2F2F2FF" else m.tabs[i].color = "0x777777FF"
    end for
    t = m.tabs[m.view]
    r = t.boundingRect()
    m.tabLine.translation = [t.translation[0], 54]
    if r.width > 0 then m.tabLine.width = r.width
end sub

sub switchView(delta as integer)
    n = m.tabs.Count()
    m.view = (m.view + delta + n) mod n
    updateTabs()
    render()
end sub

sub showDetails(n as object)
    if n = invalid or n.isHeader then return
    t = n.title + "   ·   " + n.appName
    if n.score <> "" then t = t + "   ·   Worth It " + n.score
    m.dTitle.text = t
    if n.blurb <> "" then m.dBlurb.text = n.blurb else m.dBlurb.text = "Added by you."
    m.details.visible = true
end sub

function bool0(v) as boolean
    t = type(v)
    if t = "roBoolean" or t = "Boolean" then return v
    return false
end function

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
    showDetails(m.flat[i])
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
    else if key = "right" then
        switchView(1)
        return true
    else if key = "left" then
        switchView(-1)
        return true
    end if
    return false
end function
