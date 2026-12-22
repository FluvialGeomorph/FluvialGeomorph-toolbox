-- Presentation-only source context. No status or requirement inference.
local function normalized(path)
  local parts = {}
  path = path:gsub("%%(%x%x)", function(x) return string.char(tonumber(x,16)) end)
  for part in path:gmatch("[^/]+") do
    if part == ".." then
      if #parts == 0 then return nil end
      table.remove(parts)
    elseif part ~= "." then table.insert(parts,part) end
  end
  return table.concat(parts,"/")
end

-- Frame only parser-validated marker RawBlocks, before neutralizing owner HTML.
-- Parse the complete source once: reference definitions and notes can cross spans.
local function framed_source(blocks, evidence)
  local markers=evidence and evidence.markers
  local function str(x) return pandoc.utils.stringify(x) end
  if not markers or #markers==0 then
    local frame=evidence and evidence.whole_frame and str(evidence.whole_frame) or "none"
    if frame=="matches" or frame=="local_changes" then
      local label=frame=="matches" and "Framework content" or "Framework-derived document \194\183 contains local changes"
      local contents={pandoc.Div({pandoc.Para({pandoc.Str(label)})},pandoc.Attr("",{"spec-source-label"}))}
      for _,block in ipairs(blocks) do table.insert(contents,block) end
      return {pandoc.Div(contents,pandoc.Attr("",{"spec-framework-document"},{["data-framework-framing"]=frame}))},nil
    end
    return blocks,nil
  end
  local function marker_text(m)
    local id=str(m.id)
    if str(m.event)=="start" then
      return '<!-- reproducibleai:region:start id="'..id..'" kind="'..str(evidence.regions[id].kind)..'" -->'
    end
    return '<!-- reproducibleai:region:end id="'..id..'" -->'
  end
  local lookup={}
  for _,m in ipairs(markers) do lookup[marker_text(m)]=m end
  -- A standalone closing comment without a preceding blank line is a trailing
  -- RawInline in a top-level paragraph. Lift only exact registered tokens at
  -- that edge; preserve the paragraph and never search inside nested content.
  local original_blocks=blocks
  local top_level={}
  for _,block in ipairs(blocks) do
    local trailing={}
    if block.t=="Para" then
      local inlines=pandoc.List(block.content)
      while #inlines>0 do
        local last=inlines[#inlines]
        if last.t~="RawInline" or last.format~="html" or not lookup[last.text] then break end
        table.insert(trailing,1,pandoc.RawBlock("html",last.text))
        inlines:remove(#inlines)
        if #inlines>0 and inlines[#inlines].t=="SoftBreak" then inlines:remove(#inlines) end
      end
      block=pandoc.Para(inlines)
    end
    if block.t~="Para" or #block.content>0 then table.insert(top_level,block) end
    for _,marker in ipairs(trailing) do table.insert(top_level,marker) end
  end
  blocks=top_level
  local function events(block)
    if block.t~="RawBlock" or block.format~="html" then return nil end
    local result={}
    for line in block.text:gmatch("[^\r\n]+") do
      if not line:match("^%s*$") then
        if not lookup[line] then return nil end
        table.insert(result,lookup[line])
      end
    end
    return #result>0 and result or nil
  end
  local found={}
  for _,block in ipairs(blocks) do
    for _,m in ipairs(events(block) or {}) do table.insert(found,marker_text(m)) end
  end
  if #found~=#markers then return original_blocks,"Registered markers cannot be mapped to complete top-level source blocks; source retained unsegmented." end
  for i,m in ipairs(markers) do
    if found[i]~=marker_text(m) then return original_blocks,"Registered marker order cannot be mapped safely; source retained unsegmented." end
  end
  local output,buffer={},{}
  local active=nil
  local function flush()
    if #buffer==0 and not active then return end
    local classes={active and "spec-source-region" or "spec-source-unclassified"}
    local label="Untagged source; provenance unclassified"
    local attrs={}
    if active then
      local r=evidence.regions[active]
      label=str(r.label):gsub("Declared framework%-derived source","Framework content");attrs["data-region-id"]=active;attrs["data-source-kind"]=str(r.kind)
      attrs["data-current-comparison"]=str(r.comparison)
      if r.recorded_disposition and str(r.recorded_disposition)~="" then attrs["data-recorded-disposition"]=str(r.recorded_disposition) end
    end
    local contents={pandoc.Div({pandoc.Para({pandoc.Str(label)})},pandoc.Attr("",{"spec-source-label"}))}
    for _,block in ipairs(buffer) do table.insert(contents,block) end
    table.insert(output,pandoc.Div(contents,pandoc.Attr("",classes,attrs)))
    buffer={}
  end
  for _,block in ipairs(blocks) do
    local commands=events(block)
    if commands then
      for _,m in ipairs(commands) do
        if str(m.event)=="start" then flush();active=str(m.id)
        else flush();active=nil end
      end
    else table.insert(buffer,block) end
  end
  flush()
  return output,nil
end

function Pandoc(doc)
  local function str(x) return pandoc.utils.stringify(x) end
  local source = doc.meta.source_path and str(doc.meta.source_path)
  local directory = source and source:match("^(.*)/") or ""
  local pages, assets, known = doc.meta.source_pages, doc.meta.source_assets, doc.meta.repository_files
  local requests = {}
  local function outside(target,binding)
    local key=(source or "presentation").."::"..target
    local page=str(doc.meta.request_key):gsub("[^%w%-]","-"):lower()
    local id="external-"..page.."-"..tostring(#requests+1)
    local record={kind="external",key=key,id=id,locator=target,
      note="Outside this repository. The path is not traversed, copied, or validated. This relationship does not create a build or freshness dependency."}
    if binding then
      record.note=str(binding.note)
      if binding.url then record.url=str(binding.url) end
    end
    table.insert(requests,record)
    return "external-references.html#"..id
  end
  local function resolve(target)
    return normalized(target:sub(1,1)=="/" and target:sub(2) or directory.."/"..target)
  end
  local function external(target)
    if target:match("^[%w+.-]+:") then
      if target:match("^[Ff][Ii][Ll][Ee]:") or target:match("^[Jj][Aa][Vv][Aa][Ss][Cc][Rr][Ii][Pp][Tt]:") then
        assert(false,"Active or machine-local source URL is not permitted: "..target)
      end
      return true
    end
    return target:match("^//") ~= nil
  end
  local function reference(path, locator, kind)
    assert(known[path],"Unmapped repository reference in "..(source or "presentation")..": "..path)
    table.insert(requests,{path=path,locator=locator,kind=kind})
    return str(known[path])
  end
  local loaded=false
  local framing_problem=nil
  local evidence=source and doc.meta.source_provenance and doc.meta.source_provenance[source]
  doc = doc:walk({Div=function(div)
    if div.classes:includes("spec-source") then
      if source and not loaded then
        loaded=true
        -- Pandoc parses only the selected staged Markdown as text. Quarto must
        -- not interpret owner shortcodes, YAML, or code as build instructions.
        local file=assert(io.open(str(doc.meta.source_snapshot_root).."/"..assert(normalized(source)),"r"))
        local text=file:read("*a"); file:close()
        local blocks=pandoc.read(text,"markdown-yaml_metadata_block").blocks
        div.content,framing_problem=framed_source(blocks,evidence)
        table.insert(div.content,1,pandoc.Div({pandoc.Para({pandoc.Str("Source content")})},pandoc.Attr("",{"spec-source-label","spec-source-boundary"})))
      end
      return div:walk({
        RawBlock=function(x) return pandoc.CodeBlock(x.text,pandoc.Attr("",{x.format})) end,
        RawInline=function(x) return pandoc.Code(x.text) end,
        CodeBlock=function(x)
          if x.classes:includes("mermaid") or x.classes:includes("dot") then x.classes={"text"} end
          return x
        end
      })
    end
    return div
  end})
  if framing_problem then
    doc=doc:walk({Div=function(div)
      if div.classes:includes("spec-book-guidance") then
        table.insert(div.content,pandoc.Para({pandoc.Str("Region framing unassessed: "..framing_problem)}))
      end
      return div
    end})
  end
  if source and doc.meta.presentation_assessments_dir then
    local key=str(doc.meta.request_key):gsub("[^%w%-]","-")
    local file=assert(io.open(str(doc.meta.presentation_assessments_dir).."/"..key..".json","w"))
    file:write(pandoc.json.encode({path=source,region_framing=framing_problem and "unassessed" or
      (evidence and evidence.markers and #evidence.markers>0 and "framed" or "unsegmented"),reason=framing_problem,
      whole_framing=framing_problem and "none" or (evidence and evidence.whole_frame and str(evidence.whole_frame) or "none")}))
    file:close()
  end
  doc = doc:walk({
    Header=function(h) if source then h.level=math.min(h.level+1,6) end; return h end,
    Link=function(link)
      local target=link.target
      if external(target) or target:match("^#") or target:match("^sources/") then return link end
      local binding=doc.meta.external_references and doc.meta.external_references[(source or "").."::"..target]
      if binding then
        link.target=outside(target,binding)
        link.title="Declared external source; not bundled or validated"
        return link
      end
      local path,suffix=target:match("^([^#?]*)(.*)$")
      if path=="" then return link end
      local resolved=resolve(path)
      if not resolved then
        link.target=outside(target,nil)
        link.title="External relationship; source is unassessed and not required to build this book"
        return link
      end
      if pages[resolved] then link.target=str(pages[resolved])..suffix
      elseif pages[resolved.."/README.md"] then link.target=str(pages[resolved.."/README.md"])..suffix
      elseif not source then return link
      else
        link.target=reference(resolved,suffix,"source")
        link.title="Exact repository source snapshot (outside specification chapters); locator: "..suffix
      end
      return link
    end,
    Image=function(image)
      if external(image.src) or image.src:match("^sources/") then return image end
      local path,suffix=image.src:match("^([^#?]*)(.*)$")
      local resolved=resolve(path)
      if not resolved then return pandoc.Link(image.caption,outside(image.src,nil),"External image reference; not bundled") end
      image.src=assets[resolved] and str(assets[resolved])..suffix or reference(resolved,suffix,"image")
      return image
    end
  })
  if #requests>0 then
    local key=str(doc.meta.request_key):gsub("[^%w%-]","-")
    local file=assert(io.open(str(doc.meta.reference_requests_dir).."/"..key..".json","w"))
    file:write(pandoc.json.encode(requests)); file:close()
  end
  return doc
end
