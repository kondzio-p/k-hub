"""Draws the hub's window as a web page, from the same start tools/test.py makes: python tools/preview.py <tab> > file.html"""
import html
def u(v, s, o): return f"calc({v.get(s,0)*100}% + {v.get(o,0)}px)" if v.get(s) else f"{v.get(o,0)}px"
def rgb(c): return f"rgb({int(c['R'])},{int(c['G'])},{int(c['B'])})"
def draw(n, flow=False):
    p, c, st = n["p"], n["class"], {}
    if c.startswith("UI") or not p.get("Visible", True): return ""
    kids = n["kids"]; lay = next((k for k in kids if k["class"] in ("UIListLayout", "UIGridLayout")), None)
    st["box-sizing"] = "border-box"; st["flex-shrink"] = 0; st["position"] = "relative" if flow else "absolute"
    size, auto = p.get("Size", {}), p.get("AutomaticSize", "")
    if flow != "grid":
        w, h = u(size, "XS", "XO"), u(size, "YS", "YO")
        st["width"] = "max-content" if auto in ("X", "XY") else w
        st["min-height" if auto in ("Y", "XY") else "height"] = h
    if not flow:
        pos, a = p.get("Position", {}), p.get("AnchorPoint", {})
        st["left"], st["top"] = u(pos, "XS", "XO"), u(pos, "YS", "YO")
        st["transform"] = f"translate({-a.get('X',0)*100}%,{-a.get('Y',0)*100}%)"
        if auto in ("Y", "XY"): st["position"] = "absolute" if not n.get("grow") else "relative"
    if p.get("BackgroundTransparency", 0) < 1 and "BackgroundColor3" in p: st["background"] = rgb(p["BackgroundColor3"])
    if "ZIndex" in p: st["z-index"] = p["ZIndex"]
    if p.get("ClipsDescendants") or c == "ScrollingFrame": st["overflow"] = "hidden"
    for k in kids:
        q = k["p"]
        if k["class"] == "UICorner": st["border-radius"] = f"{q['CornerRadius']['Offset']}px"
        if k["class"] == "UIStroke": st["box-shadow"] = f"0 0 0 1px {rgb(q['Color'])}"
        if k["class"] == "UIPadding": st["padding"] = " ".join(f"{q['Padding'+s]['Offset']}px" for s in ("Top", "Right", "Bottom", "Left"))
    text = p.get("Text", ""); inner = ""
    if c.startswith("Text"):
        st.update({"font-size": f"{p.get('TextSize',14)*.92}px", "color": rgb(p.get("TextColor3", {"R":255,"G":255,"B":255})), "font-weight": {"Medium": 500, "Bold": 700}.get(p.get("Font","").replace("BuilderSans",""), 400), "display": "flex",
          "align-items": "flex-start" if p.get("TextYAlignment") == "Top" else "center", "justify-content": {"Left": "flex-start", "Right": "flex-end"}.get(p.get("TextXAlignment"), "center")})
        if c == "TextBox" and not text: text = p.get("PlaceholderText", ""); st["color"] = rgb(p["PlaceholderColor3"])
        wrap = "normal" if p.get("TextWrapped") else "nowrap"
        inner = f'<span style="white-space:{wrap};overflow:hidden;text-overflow:ellipsis;line-height:1.2">{html.escape(text)}</span>' if text else ""
    order = sorted(kids, key=lambda k: k["p"].get("LayoutOrder", 0)) if lay else kids
    if lay:
        q = lay["p"]
        if lay["class"] == "UIGridLayout": st.update({"display": "grid", "grid-template-columns": "1fr 1fr 1fr", "gap": "6px", "grid-auto-rows": "30px"})
        else: st.update({"display": "flex", "flex-direction": "row" if q.get("FillDirection") == "Horizontal" else "column", "gap": f"{q['Padding']['Offset']}px"})
        inner += "".join(draw(k, "grid" if lay["class"] == "UIGridLayout" else "list") for k in order)
    else:
        # (an automatic height is the lowest child's: the children share one grid cell, so they stretch it)
        if auto == "Y" and not c.startswith("Text"):
            st["display"] = "grid"
            for k in kids:
                body = draw(k)
                if not body: continue
                a, pos, sz = k["p"].get("AnchorPoint", {}), k["p"].get("Position", {}), k["p"].get("Size", {})
                left = f"calc({(pos.get('XS',0)-a.get('X',0)*sz.get('XS',0))*100}% + {pos.get('XO',0)-a.get('X',0)*sz.get('XO',0)}px)"
                inner += body.replace("position:absolute", "position:relative;grid-area:1/1", 1).replace("transform:", "x-t:", 1).replace("left:", f"left:{left};x-l:", 1)
        else: inner += "".join(draw(k) for k in kids)
    css = ";".join(f"{a}:{b}" for a, b in st.items())
    return f'<div style="{html.escape(css)}">{inner}</div>'
def page(tree): return '<body style="margin:0;background:#8a8f96;font-family:Segoe UI,Arial"><div style="position:relative;width:1100px;height:720px">' + draw(tree) + "</div>"
if __name__ == "__main__":
    import json, pathlib, sys
    sys.argv = [sys.argv[0], str(pathlib.Path(__file__).resolve().parent.parent)] + sys.argv[1:]
    import io, contextlib
    with contextlib.redirect_stdout(io.StringIO()): import test
    L, G = test.whole({})
    # (a made-up moment of play, so that the Status page has something to show)
    L.execute("""local BA = HUB.BuildAI
      BA.overview = function() return { now = "Rack a node", detail = "For 4s", crewLine = "4 hired, 4 working, 2 waiting. About 1h 12m of work left.",
        crew = { { bay = "J3", what = "A8 rack", busy = true, share = 0.71 }, { bay = "J4", what = "A8 rack", busy = true, share = 0.32 }, { bay = "J5", what = "A8 rack", busy = false, share = 0 } },
        next = { "Plug in power: rack J3 rail 3", "Fiber for rack J3", "Buy Ready-built A8 node", "Order: 4x Ready-built A8 node ($161.39M)", "Warehouse visit: once the hall is idle or old orders wait there" },
        waiting = { "Delivery: 4x NodeGenABuilt, in 42s", "Delivery: 2x RackR4L, in 18s", "Training: Gen 8, 61%" }, why = { "The shop takes no more orders until some land." } } end
      BA.started = true BA.job = "Rack a node" BA.paused = function() return false end
      for _, t in ipairs({ "Rack bolted into bay J3.", "Rack J3 has power.", "Corbel A8 on rail 1 of rack J3.", "Corbel A8 switched on." }) do BA.note(t) end
      for _, id in ipairs(BA.FULL) do HUB.Config.set("buildai." .. id, true) end run(3)""")
    out = pathlib.Path(sys.argv[2]); out.mkdir(exist_ok=True)
    for tab in [t.title for t in G.HUB.Window.order.values()]:
        G.HUB.Window.go(tab)
        (out/f"{tab}.html").write_text(page(test.table(L.eval("dump(HUB.Window.root)"))), encoding="utf-8")
