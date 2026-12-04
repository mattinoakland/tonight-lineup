' Views, in tab order.
' 0 Tonight: shows you're watching that are out   1 Discover   2 Upcoming   3 By app
' 4 Browse: the same shows as rows of posters (Right/Left scroll a row, OK opens, Play adds or removes from Tonight)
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
    m.tabsGroup = m.top.findNode("tabs")
    m.tabs = [m.top.findNode("tab0"), m.top.findNode("tab1"), m.top.findNode("tab2"), m.top.findNode("tab3"), m.top.findNode("tab4")]
    m.browse = m.top.findNode("browse")
    m.rows = m.top.findNode("rows")
    m.heroArt = m.top.findNode("heroArt")
    m.hTitle = m.top.findNode("hTitle")
    m.hStatus = m.top.findNode("hStatus")
    m.hMeta = m.top.findNode("hMeta")
    m.hBlurb = m.top.findNode("hBlurb")
    m.hTitle.font = mkFont("font:BoldSystemFontFile", 64)
    m.hStatus.font = mkFont("font:BoldSystemFontFile", 32)
    m.hMeta.font = mkFont("font:SystemFontFile", 30)
    m.hBlurb.font = mkFont("font:SystemFontFile", 30)
    m.rows.rowLabelFont = mkFont("font:BoldSystemFontFile", 32)
    m.rowNodes = []        ' Browse: rowNodes[row][col] = the poster's content node
    m.browsePos = [0, 0]
    m.rowTitles = []
    m.keepShow = invalid   ' after Play: { row, id } so focus stays on that poster even if rows shift
    m.rows.observeField("rowItemFocused", "onPosterFocused")
    m.rows.observeField("rowItemSelected", "onPosterSelected")
    m.top.findNode("heading").font = mkFont("font:BoldSystemFontFile", 60)
    m.clock = m.top.findNode("clock")
    m.clock.font = mkFont("font:SystemFontFile", 36)
    m.dayNum = -1
    m.clockTimer = CreateObject("roSGNode", "Timer")
    m.clockTimer.repeat = true
    m.clockTimer.duration = 20
    m.clockTimer.observeField("fire", "onClock")
    m.clockTimer.control = "start"
    onClock()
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
    m.keepIndex = -1
    m.col = 0              ' 0 = the show (OK opens it), 1 = the row's button
    m.btnNode = invalid
    m.inTabs = true
    m.settling = false
    m.sending = false
    m.sendAgain = false
    m.warnedNoToken = false
    m.reg = CreateObject("roRegistrySection", "lineup")
    m.marks = loadMarks()  ' id -> { id, act: "watch"|"unwatch", at, sent }

    m.list.observeField("itemFocused", "onItemFocused")
    m.list.observeField("itemSelected", "onSelect")
    m.toastTimer = CreateObject("roSGNode", "Timer")
    m.toastTimer.duration = 3
    m.toastTimer.observeField("fire", "hideToast")
    m.settleTimer = CreateObject("roSGNode", "Timer")
    m.settleTimer.duration = 0.3
    m.settleTimer.observeField("fire", "onSettled")
    m.refreshTimer = CreateObject("roSGNode", "Timer")
    m.refreshTimer.duration = 900
    m.refreshTimer.repeat = true
    m.refreshTimer.observeField("fire", "loadFeed")
    m.refreshTimer.control = "start"
    m.top.setFocus(true)
    updateTabs()
    loadFeed()
end sub

' Today's date and time in the corner. When the day rolls over, redraw so "tomorrow" becomes "today".
sub onClock()
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    h = now.GetHours()
    ampm = "AM"
    if h >= 12 then ampm = "PM"
    h12 = h mod 12
    if h12 = 0 then h12 = 12
    mi = now.GetMinutes()
    mm = mi.ToStr()
    if mi < 10 then mm = "0" + mm
    m.clock.text = now.GetWeekday() + ", " + monthName(now.GetMonth()) + " " + now.GetDayOfMonth().ToStr() + "   " + h12.ToStr() + ":" + mm + " " + ampm
    d = todayNum()
    if m.dayNum >= 0 and d <> m.dayNum and m.data <> invalid then
        m.keepIndex = m.list.itemFocused
        render()
    end if
    m.dayNum = d
end sub

function monthName(mo as integer) as string
    names = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    return names[mo - 1]
end function

' Days since 1970 for a YYYY-MM-DD date (calendar day, no time zone shifts).
function dayNumOf(iso as string) as integer
    dt = CreateObject("roDateTime")
    dt.FromISO8601String(iso + "T00:00:00Z")
    return Int(dt.AsSeconds() / 86400)
end function

function todayNum() as integer
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    mo = now.GetMonth()
    d = now.GetDayOfMonth()
    iso = now.GetYear().ToStr() + "-"
    if mo < 10 then iso = iso + "0"
    iso = iso + mo.ToStr() + "-"
    if d < 10 then iso = iso + "0"
    return dayNumOf(iso + d.ToStr())
end function

' A date in plain words, relative to today: today, tomorrow, this Friday, next Tuesday, in 3 weeks, last week...
function relDay(iso as string) as string
    diff = dayNumOf(iso) - todayNum()
    dt = CreateObject("roDateTime")
    dt.FromISO8601String(iso + "T12:00:00Z")
    wd = dt.GetWeekday()
    if diff = 0 then return "today"
    if diff = 1 then return "tomorrow"
    if diff = -1 then return "yesterday"
    if diff >= 2 and diff <= 6 then return "this " + wd
    if diff >= 7 and diff <= 13 then return "next " + wd
    if diff >= 14 and diff <= 48 then return "in " + Int((diff + 3) / 7).ToStr() + " weeks"
    if diff > 48 then return "in " + monthName(dt.GetMonth())
    if diff <= -2 and diff >= -6 then return wd
    if diff <= -7 and diff >= -13 then return "last week"
    return Int((-diff + 3) / 7).ToStr() + " weeks ago"
end function

' Swaps each {YYYY-MM-DD} in a feed note for plain words.
function plainDates(t as string) as string
    out = ""
    i = 1
    while true
        a = Instr(i, t, "{")
        if a = 0 then exit while
        b = Instr(a, t, "}")
        if b = 0 or b - a <> 11 then exit while
        out = out + Mid(t, i, a - i) + relDay(Mid(t, a + 1, 10))
        i = b + 1
    end while
    return out + Mid(t, i)
end function

function noteOf(it as object) as string
    if str0(it.noteT) <> "" then return plainDates(str0(it.noteT))
    return str0(it.note)
end function

function statusOf(it as object) as string
    if str0(it.statusT) <> "" then return capFirst(plainDates(str0(it.statusT)))
    return str0(it.statusText)
end function

function capFirst(t as string) as string
    if t = "" then return t
    return UCase(Left(t, 1)) + Mid(t, 2)
end function

function mkFont(uri as string, size as integer) as object
    f = CreateObject("roSGNode", "Font")
    f.uri = uri
    f.size = size
    return f
end function

' ---------- feed ----------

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
    sendPending()
end sub

sub onFeed()
    first = (m.data = invalid)
    m.data = m.feedTask.result
    print "[feed] loaded, generated "; str0(m.data.generatedAt); " via "; str0(m.data.feedVia)
    pruneMarks()
    render()
    ' First load: start in Tonight's list if it has shows, otherwise on the tabs.
    if first and m.flat.Count() > 0 then exitTabs()
    sendPending()
end sub

' ---------- marks made on this TV ----------

function loadMarks() as object
    t = m.reg.Read("marks")
    if t <> "" then
        d = ParseJson(t)
        if d <> invalid then return d
    end if
    return {}
end function

sub saveMarks()
    m.reg.Write("marks", FormatJson(m.marks))
    m.reg.Flush()
end sub

' Every show in the feed by id (each view repeats the same show data).
function allItems() as object
    idx = {}
    d = m.data
    if d = invalid then return idx
    lists = [d.sections]
    if d.views <> invalid then
        for each k in ["upcoming", "discover", "apps"]
            if d.views[k] <> invalid then lists.Push(d.views[k])
        end for
    end if
    for each secs in lists
        for each sec in secs
            if sec.items <> invalid then
                for each it in sec.items
                    if it.id <> invalid then
                        if not idx.DoesExist(it.id) then idx[it.id] = it
                    end if
                end for
            end if
        end for
    end for
    return idx
end function

' Drop marks the feed already shows (the hourly sync applied them), or that are over 3 days old.
sub pruneMarks()
    idx = allItems()
    nowS = CreateObject("roDateTime").AsSeconds()
    changed = false
    for each id in m.marks.Keys()
        mk = m.marks[id]
        it = idx[id]
        want = (mk.act = "watch")
        applied = false
        if mk.sent = true and it <> invalid then applied = (bool0(it.watching) = want)
        if applied or (nowS - mk.at > 259200) then
            m.marks.Delete(id)
            changed = true
        end if
    end for
    if changed then saveMarks()
end sub

' Is this show on your list, counting marks made here that the feed doesn't show yet?
function isWatching(it as object) as boolean
    if it.id <> invalid then
        if m.marks.DoesExist(it.id) then return (m.marks[it.id].act = "watch")
    end if
    return bool0(it.watching)
end function

sub addMark(id as string, act as string)
    m.marks[id] = { id: id, act: act, at: CreateObject("roDateTime").AsSeconds(), sent: false }
    saveMarks()
    sendPending()
end sub

sub sendPending()
    print "[inbox] pending marks: "; FormatJson(m.marks)
    if m.sending then
        m.sendAgain = true
        return
    end if
    out = []
    for each id in m.marks
        mk = m.marks[id]
        if mk.sent <> true then out.Push({ id: mk.id, act: mk.act, at: mk.at })
    end for
    if out.Count() = 0 then return
    m.sending = true
    m.inbox = CreateObject("roSGNode", "InboxTask")
    m.inbox.marks = out
    m.inbox.observeField("done", "onSent")
    m.inbox.control = "run"
end sub

sub onSent()
    m.sending = false
    for each key in m.inbox.sent
        parts = key.Split("|")
        id = parts[0]
        if m.marks.DoesExist(id) then
            if m.marks[id].at.ToStr() = parts[1] then m.marks[id].sent = true
        end if
    end for
    saveMarks()
    if Left(m.inbox.error, 4) = "http" then
        showToast("Couldn't sync to your phone (" + m.inbox.error + "). Will retry.")
    else if m.inbox.error = "notoken" and not m.warnedNoToken then
        m.warnedNoToken = true
        showToast("Saved on this TV. Phone sync isn't set up yet.")
    end if
    if m.sendAgain then
        m.sendAgain = false
        sendPending()
    end if
end sub

' ---------- building each view (feed + marks made here) ----------

sub pushByStatus(it as object, nowL as object, doneL as object)
    if it.status = "now" then
        nowL.Push(it)
    else if it.status = "done" then
        doneL.Push(it)
    end if
end sub

function viewSections() as object
    d = m.data
    if d = invalid then return []
    hasViews = (d.views <> invalid)
    idx = allItems()
    if m.view = 0 then
        ' Tonight: on your list and out now.
        nowL = []
        doneL = []
        have = {}
        for each s in d.sections
            if hasViews or s.key = "now" or s.key = "done" then
                for each it in s.items
                    if it.id <> invalid then have[it.id] = true
                    if isWatching(it) then pushByStatus(it, nowL, doneL)
                end for
            end if
        end for
        for each id in m.marks
            it = idx[id]
            if it <> invalid and not have.DoesExist(id) then
                if m.marks[id].act = "watch" then pushByStatus(it, nowL, doneL)
            end if
        end for
        secs = []
        if nowL.Count() > 0 then secs.Push({ key: "now", title: "New episodes", items: nowL })
        if doneL.Count() > 0 then secs.Push({ key: "done", title: "Ready to binge", items: doneL })
        return secs
    else if m.view = 1 then
        ' Discover: hide anything you've added here.
        src = []
        if hasViews then
            if d.views.discover <> invalid then src = d.views.discover
        end if
        secs = []
        for each s in src
            items = []
            for each it in s.items
                if not isWatching(it) then items.Push(it)
            end for
            if items.Count() > 0 then secs.Push({ key: s.key, title: s.title, items: items })
        end for
        return secs
    else if m.view = 2 then
        ' Upcoming: on your list and not out yet, by release date, grouped by month.
        all = []
        have = {}
        if hasViews then
            if d.views.upcoming <> invalid then
                for each s in d.views.upcoming
                    for each it in s.items
                        have[it.id] = true
                        ' Coming-up shows stay whether or not they're on your list; undated ones only while on it.
                        if isWatching(it) or bool0(it.coming) then all.Push(it)
                    end for
                end for
            end if
        end if
        for each id in m.marks
            it = idx[id]
            if it <> invalid and not have.DoesExist(id) then
                if m.marks[id].act = "watch" and (it.status = "soon" or it.status = "wait") then all.Push(it)
            end if
        end for
        all = sortByWhen(all)
        secs = []
        for each it in all
            g = "No date yet"
            if it.whenGroup <> invalid then
                if it.whenGroup <> "" then g = it.whenGroup
            end if
            if secs.Count() = 0 then
                secs.Push({ key: "up", title: g, items: [] })
            else if secs[secs.Count() - 1].title <> g then
                secs.Push({ key: "up", title: g, items: [] })
            end if
            secs[secs.Count() - 1].items.Push(it)
        end for
        return secs
    else
        if hasViews then
            if d.views.apps <> invalid then return d.views.apps
        end if
    end if
    return []
end function

' Stable insertion sort on whenKey (shows with no date sort last).
function sortByWhen(a as object) as object
    out = []
    for each it in a
        k = 99999999
        if it.whenKey <> invalid then k = it.whenKey
        insertAt = out.Count()
        for j = 0 to out.Count() - 1
            kj = 99999999
            if out[j].whenKey <> invalid then kj = out[j].whenKey
            if k < kj then
                insertAt = j
                exit for
            end if
        end for
        out.Push(invalid)
        for j = out.Count() - 1 to insertAt + 1 step -1
            out[j] = out[j - 1]
        end for
        out[insertAt] = it
    end for
    return out
end function

sub render()
    if m.data = invalid then return
    if m.view = 4 then
        renderBrowse()
        return
    end if
    m.browse.visible = false
    m.list.visible = true
    m.subLabel.visible = true
    root = CreateObject("roSGNode", "ContentNode")
    m.flat = []
    clearBtn()
    newCount = 0
    showCount = 0
    for each sec in viewSections()
        if sec.items <> invalid and sec.items.Count() > 0 then
            h = root.CreateChild("ContentNode")
            h.addFields({ isHeader: true })
            h.title = str0(sec.title)
            m.flat.Push(h)
            for each it in sec.items
                w = isWatching(it)
                btn = "Remove"
                if not w then btn = "+ Tonight"
                n = root.CreateChild("ContentNode")
                n.addFields({
                    isHeader: false, showId: str0(it.id),
                    appName: str0(it.appName), appColor: str0(it.color), channelId: str0(it.channelId),
                    contentId: str0(it.contentId), mediaType: str0(it.mediaType), note: noteOf(it),
                    genre: str0(it.genre), status: str0(it.status), statusText: statusOf(it), score: str0(it.score),
                    blurb: str0(it.blurb), rank: str0(it.rank), liked: bool0(it.liked), watching: w,
                    btnText: btn, btnFocus: false, onList: (w and (m.view = 2 or m.view = 3))
                })
                n.title = str0(it.t)
                m.flat.Push(n)
                showCount = showCount + 1
            end for
            if sec.key = "now" then newCount = sec.items.Count()
        end if
    end for

    ' Where focus lands: the same spot after an add/remove, else the first show.
    target = 1
    if m.keepIndex >= 0 then target = m.keepIndex
    m.keepIndex = -1
    if target > m.flat.Count() - 1 then target = m.flat.Count() - 1
    if target >= 0 then
        if m.flat[target].isHeader then
            if target + 1 < m.flat.Count() then target = target + 1 else target = target - 1
        end if
    end if
    ' Replacing the content fires a burst of focus changes; ignore them briefly.
    m.settling = true
    m.lastFocus = target
    m.list.content = root
    if target > 0 then m.list.jumpToItem = target
    m.settleTimer.control = "stop"
    m.settleTimer.control = "start"

    updated = ""
    if m.data.updated <> invalid then
        if m.data.updated <> "" then updated = "   ·   Updated " + m.data.updated
    end if
    if m.view = 0 then
        if newCount = 1 then
            m.subLabel.text = "1 of your shows has new episodes" + updated
        else if newCount > 1 then
            m.subLabel.text = newCount.ToStr() + " of your shows have new episodes" + updated
        else if showCount > 0 then
            m.subLabel.text = "Your shows, ready to watch" + updated
        else
            m.subLabel.text = "Nothing on Tonight yet" + updated
        end if
    else if m.view = 1 then
        m.subLabel.text = "Shows you can start right now that clear the bar. New and airing first." + updated
    else if m.view = 2 then
        m.subLabel.text = "Premieres and returns coming up, plus your shows that aren't out yet. Yours move to Tonight when they arrive." + updated
    else
        m.subLabel.text = "Each app's shows that clear the bar, best first." + updated
    end if

    if showCount = 0 then
        m.details.visible = false
        if m.view = 0 then
            m.empty.text = "Press Right to go to Discover. Find a show you're watching, press Right to highlight + Tonight, then OK."
        else if m.view = 1 then
            m.empty.text = "You've been through everything here. New picks show up as the list refreshes."
        else if m.view = 2 then
            m.empty.text = "Nothing with a release date coming up right now."
        else
            m.empty.text = "Nothing to show yet. Press * to refresh."
        end if
        m.empty.visible = true
        enterTabs()
    else
        m.empty.visible = false
        if target >= 0 then showDetails(m.flat[target])
        if not m.inTabs then m.list.setFocus(true)
    end if
end sub

sub onSettled()
    m.settling = false
    i = m.list.itemFocused
    if i < 0 or i >= m.flat.Count() then return
    if m.flat[i].isHeader then
        if i + 1 < m.flat.Count() then
            m.lastFocus = i + 1
            m.list.jumpToItem = i + 1
        end if
        return
    end if
    m.lastFocus = i
    showDetails(m.flat[i])
end sub

' ---------- tabs and focus ----------

sub updateTabs()
    for i = 0 to m.tabs.Count() - 1
        if i = m.view then
            if m.inTabs then m.tabs[i].color = "0xFF5A1FFF" else m.tabs[i].color = "0xF2F2F2FF"
        else
            m.tabs[i].color = "0x777777FF"
        end if
    end for
    t = m.tabs[m.view]
    r = t.boundingRect()
    m.tabLine.translation = [t.translation[0], 54]
    if r.width > 0 then m.tabLine.width = r.width
    if m.inTabs then m.tabLine.height = 8 else m.tabLine.height = 4
end sub

sub enterTabs()
    clearBtn()
    m.inTabs = true
    ' Give focus to the tab row itself so the list can't keep it (and keep scrolling) behind our back.
    m.tabsGroup.setFocus(true)
    updateTabs()
end sub

sub exitTabs()
    if m.view = 4 then
        if m.rowNodes.Count() = 0 then return
        m.inTabs = false
        m.rows.setFocus(true)
        updateTabs()
        return
    end if
    if m.flat.Count() = 0 then return
    m.inTabs = false
    m.list.setFocus(true)
    updateTabs()
end sub

sub switchView(delta as integer)
    n = m.tabs.Count()
    m.view = (m.view + delta + n) mod n
    m.browsePos = [0, 0]
    updateTabs()
    render()
end sub

sub clearBtn()
    if m.btnNode <> invalid then m.btnNode.btnFocus = false
    m.btnNode = invalid
    m.col = 0
end sub

sub setCol(c as integer)
    i = m.list.itemFocused
    if i < 0 or i >= m.flat.Count() then return
    n = m.flat[i]
    if n.isHeader then return
    if c = 1 and n.btnText = "" then return
    clearBtn()
    if c = 1 then
        n.btnFocus = true
        m.btnNode = n
        m.col = 1
    end if
end sub

sub showDetails(n as object)
    if n = invalid then return
    if n.isHeader then return
    t = n.title + "   ·   " + n.appName
    if n.score <> "" then t = t + "   ·   Worth It " + n.score
    m.dTitle.text = t
    if n.blurb <> "" then m.dBlurb.text = n.blurb else m.dBlurb.text = "Added by you."
    m.details.visible = true
end sub

' Keep focus off section headers. Moving up onto the very first one goes to the tabs.
sub onItemFocused()
    if m.settling then return
    i = m.list.itemFocused
    if i < 0 or i >= m.flat.Count() then return
    clearBtn()
    if m.flat[i].isHeader then
        if i = 0 and m.lastFocus > 0 and not m.inTabs then
            m.lastFocus = 1
            if m.flat.Count() > 1 then m.list.jumpToItem = 1
            enterTabs()
            return
        else if i >= m.lastFocus and i + 1 < m.flat.Count() then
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

' ---------- actions ----------

sub onSelect()
    i = m.list.itemSelected
    if i < 0 or i >= m.flat.Count() then return
    n = m.flat[i]
    if n.isHeader then return
    if m.col = 1 then
        doButton(n, i)
        return
    end if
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

sub doButton(n as object, i as integer)
    if n.showId = "" then return
    if n.btnText = "+ Tonight" then
        addMark(n.showId, "watch")
        if n.status = "soon" or n.status = "wait" then
            showToast("Added " + n.title + ". It's in Upcoming until it's out.")
        else
            showToast("Added " + n.title + " to Tonight")
        end if
    else
        addMark(n.showId, "unwatch")
        showToast("Removed " + n.title)
    end if
    m.keepIndex = i
    render()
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

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "options" then
        showToast("Refreshing…")
        loadFeed()
        return true
    end if
    ' Rewind / fast-forward change views from anywhere, even far down a list.
    if key = "rewind" or key = "fastforward" then
        d = 1
        if key = "rewind" then d = -1
        m.keepIndex = -1
        switchView(d)
        return true
    end if
    ' Trust where focus really is, not just our flag: Left/Right only change views on the tab row.
    if m.list.hasFocus() or m.rows.hasFocus() then
        if m.inTabs then
            m.inTabs = false
            updateTabs()
        end if
    else if not m.inTabs then
        m.inTabs = true
        updateTabs()
    end if
    if m.inTabs then
        if key = "right" then
            switchView(1)
            return true
        else if key = "left" then
            switchView(-1)
            return true
        else if key = "down" or key = "OK" then
            exitTabs()
            return true
        end if
        return false
    end if
    ' In Browse's rows: the rows scroll themselves; keys that reach here are at a row's end.
    if m.view = 4 then
        if key = "play" then
            togglePoster()
        else if key = "up" or key = "back" then
            enterTabs()
        end if
        return true
    end if
    ' In the list.
    if key = "right" then
        setCol(1)
        return true
    else if key = "left" then
        setCol(0)
        return true
    else if key = "up" or key = "back" then
        enterTabs()
        return true
    end if
    return false
end function

' ---------- Browse: poster rows ----------

' Rows built from the other views: your shows, new and airing, the rest of Discover, coming up, then each app.
function browseRows() as object
    saved = m.view
    rows = []
    m.view = 0
    mine = []
    for each sec in viewSections()
        for each it in sec.items
            mine.Push(it)
        end for
    end for
    if mine.Count() > 0 then rows.Push({ title: "Tonight", items: mine })
    m.view = 1
    airing = []
    rest = []
    for each sec in viewSections()
        for each it in sec.items
            if it.status = "now" then airing.Push(it) else rest.Push(it)
        end for
    end for
    if airing.Count() > 0 then rows.Push({ title: "New episodes out now", items: airing })
    if rest.Count() > 0 then rows.Push({ title: "Worth starting", items: rest })
    m.view = 2
    coming = []
    for each sec in viewSections()
        for each it in sec.items
            if coming.Count() < 40 then coming.Push(it)
        end for
    end for
    if coming.Count() > 0 then rows.Push({ title: "Coming up", items: coming })
    m.view = 3
    for each sec in viewSections()
        if sec.items.Count() > 0 then rows.Push({ title: "Top on " + str0(sec.title), items: sec.items })
    end for
    m.view = saved
    return rows
end function

sub renderBrowse()
    m.list.visible = false
    m.subLabel.visible = false
    m.details.visible = false
    m.empty.visible = false
    m.browse.visible = true
    root = CreateObject("roSGNode", "ContentNode")
    m.rowNodes = []
    m.rowTitles = []
    for each r in browseRows()
        row = root.CreateChild("ContentNode")
        row.title = r.title
        m.rowTitles.Push(r.title)
        nodes = []
        for each it in r.items
            n = row.CreateChild("ContentNode")
            n.addFields({
                showId: str0(it.id), poster: str0(it.poster), backdrop: str0(it.backdrop),
                appName: str0(it.appName), channelId: str0(it.channelId), contentId: str0(it.contentId),
                mediaType: str0(it.mediaType), status: str0(it.status), statusText: statusOf(it), note: noteOf(it),
                genre: str0(it.genre), score: str0(it.score), blurb: str0(it.blurb), watching: isWatching(it)
            })
            n.title = str0(it.t)
            nodes.Push(n)
        end for
        m.rowNodes.Push(nodes)
    end for
    m.rows.content = root
    if m.rowNodes.Count() = 0 then
        m.empty.text = "Nothing to show yet. Press * to refresh."
        m.empty.visible = true
        enterTabs()
        return
    end if
    ' Stay on the same poster after a refresh or an add/remove.
    r = m.browsePos[0]
    c = m.browsePos[1]
    if m.keepShow <> invalid then
        found = findPoster(m.keepShow.id, m.keepShow.row)
        if found = invalid then found = findPoster(m.keepShow.id, "")
        if found <> invalid then
            r = found[0]
            c = found[1]
        end if
        m.keepShow = invalid
    end if
    if r >= m.rowNodes.Count() then r = m.rowNodes.Count() - 1
    if c >= m.rowNodes[r].Count() then c = m.rowNodes[r].Count() - 1
    m.browsePos = [r, c]
    if r > 0 or c > 0 then m.rows.jumpToRowItem = [r, c]
    showHero(m.rowNodes[r][c])
    if not m.inTabs then m.rows.setFocus(true)
end sub

' Where a show is in the rows: in the row with that title, or (title "") the first row that has it.
function findPoster(id as string, rowTitle as string) as object
    for r = 0 to m.rowNodes.Count() - 1
        if rowTitle = "" or m.rowTitles[r] = rowTitle then
            for c = 0 to m.rowNodes[r].Count() - 1
                if m.rowNodes[r][c].showId = id then return [r, c]
            end for
        end if
    end for
    return invalid
end function

function posterAt(pos as object) as object
    if pos = invalid or pos.Count() < 2 then return invalid
    r = pos[0]
    c = pos[1]
    if r < 0 or r >= m.rowNodes.Count() then return invalid
    if c < 0 or c >= m.rowNodes[r].Count() then return invalid
    return m.rowNodes[r][c]
end function

sub onPosterFocused()
    n = posterAt(m.rows.rowItemFocused)
    if n = invalid then return
    m.browsePos = [m.rows.rowItemFocused[0], m.rows.rowItemFocused[1]]
    showHero(n)
end sub

sub showHero(n as object)
    if n = invalid then return
    m.hTitle.text = n.title
    st = n.statusText
    if n.note <> "" then st = n.note
    m.hStatus.text = st
    parts = [n.appName]
    if n.score <> "" then parts.Push("Worth It " + n.score)
    if n.genre <> "" then parts.Push(n.genre)
    if n.watching then parts.Push("On Tonight")
    m.hMeta.text = parts.Join("   ·   ")
    m.hBlurb.text = n.blurb
    if n.backdrop <> "" then m.heroArt.uri = n.backdrop else m.heroArt.uri = n.poster
end sub

sub onPosterSelected()
    n = posterAt(m.rows.rowItemSelected)
    if n = invalid then return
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

' Play on a poster adds it to Tonight, or takes it off.
sub togglePoster()
    n = posterAt(m.browsePos)
    if n = invalid or n.showId = "" then return
    m.keepShow = { id: n.showId, row: m.rowTitles[m.browsePos[0]] }
    if n.watching then
        addMark(n.showId, "unwatch")
        showToast("Removed " + n.title + " from Tonight")
    else
        addMark(n.showId, "watch")
        if n.status = "soon" or n.status = "wait" then
            showToast("Added " + n.title + ". It's in Upcoming until it's out.")
        else
            showToast("Added " + n.title + " to Tonight")
        end if
    end if
    render()
end sub
