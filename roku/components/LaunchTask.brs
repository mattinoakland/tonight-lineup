sub init()
    m.top.functionName = "launch"
end sub

' Opens another Roku app (optionally straight to a show).
' 1st try: Roku's External Control Protocol on this device.
' 2nd try: roAppManager.LaunchApp, where the Roku OS offers it.
sub launch()
    t = m.top.target
    ok = false
    if t <> invalid and t.channelId <> invalid then
        params = ""
        if t.contentId <> invalid and t.contentId <> "" then
            mt = "series"
            if t.mediaType <> invalid and t.mediaType <> "" then mt = t.mediaType
            params = "?contentId=" + t.contentId + "&mediaType=" + mt
        end if
        ut = CreateObject("roUrlTransfer")
        ut.SetUrl("http://localhost:8060/launch/" + t.channelId + params)
        port = CreateObject("roMessagePort")
        ut.SetMessagePort(port)
        if ut.AsyncPostFromString("") then
            msg = wait(5000, port)
            if msg <> invalid then
                code = msg.GetResponseCode()
                ok = (code >= 200 and code < 300)
            end if
        end if
        if not ok then
            try
                am = CreateObject("roAppManager")
                p = {}
                if t.contentId <> invalid and t.contentId <> "" then p = { contentId: t.contentId, mediaType: "series" }
                am.LaunchApp(t.channelId, "", p)
                ok = true
            catch e
                ok = false
            end try
        end if
    end if
    m.top.ok = ok
    m.top.done = true
end sub
