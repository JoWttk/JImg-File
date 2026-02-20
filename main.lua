local jimg = require("jimg")
local nativefs = require("nativefs")

-- TODO: Ctrl+A nao funcionando
-- ta ruim mas tafuncioinando oko lol

local mode = "menu"
local status = "Arraste PNG/JPG para converter\nou .jimg para abrir"
local image
local imgW, imgH
local pixelsData
local inputText = ""
local selectAll = false
local cursorBlink = 0
local saveDir = ""
local fileName = ""
local MARGIN = 40
local button = { x = 10, y = 10, w = 110, h = 32 }

local function getBaseName(path)
    return path:match("([^/\\]+)$") or path
end

local function removeExtension(filename)
    return filename:match("(.+)%..+$") or filename
end

local function reset()
    mode = "menu"
    image = nil
    pixelsData = nil
    inputText = ""
    saveDir = ""
    fileName = ""
    status = "Arraste PNG/JPG para converter\nou .jimg para abrir"
    love.window.setMode(520, 320, { resizable = false })
end

function love.load()
    love.graphics.setBackgroundColor(0.12, 0.12, 0.12)
    love.window.setTitle("JIMG Image Tool")
end

function love.filedropped(file)
    file:open("r")
    local data = file:read()
    local fullName = file:getFilename()
    file:close()

    love.filesystem.write("temp", data)

    if fullName:lower():match("%.jimg$") then
        openJIMG("temp")
    else
        convertImage("temp", fullName)
    end

    love.filesystem.remove("temp")
end

function convertImage(temp, fullName)
    local ok, imgData = pcall(love.image.newImageData, temp)
    if not ok then
        status = "Imagem inválida"
        return
    end

    local w, h = imgData:getDimensions()
    local pixels = {}

    for y = 0, h - 1 do
        for x = 0, w - 1 do
            local r, g, b, a = imgData:getPixel(x, y)
            pixels[#pixels + 1] = math.floor(r * 255)
            pixels[#pixels + 1] = math.floor(g * 255)
            pixels[#pixels + 1] = math.floor(b * 255)
            pixels[#pixels + 1] = math.floor(a * 255)
        end
    end

    pixelsData = { w = w, h = h, pixels = pixels }
    inputText = nativefs.getWorkingDirectory()
    mode = "dir"
    status = "Digite ou cole o DIRETÓRIO\nENTER = confirmar | ESC = cancelar"
end

function openJIMG(path)
    local data = love.filesystem.read(path)
    local tempPath = nativefs.getWorkingDirectory() .. "/temp.jimg"
    nativefs.write(tempPath, data)
    
    local ok, w, h, c, pixels = pcall(jimg.load, tempPath)
    
    nativefs.remove(tempPath)
    
    if not ok then
        status = "Erro ao abrir .jimg:\n" .. tostring(w)
        return
    end
    
    local imgData = love.image.newImageData(w, h)

    local i = 1
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            imgData:setPixel(
                x, y,
                pixels[i] / 255,
                pixels[i + 1] / 255,
                pixels[i + 2] / 255,
                pixels[i + 3] / 255
            )
            i = i + c
        end
    end

    image = love.graphics.newImage(imgData)
    imgW, imgH = w, h

    love.window.setMode(
        w + MARGIN * 2,
        h + MARGIN * 2,
        { resizable = false }
    )

    mode = "viewer"
end

function love.textinput(t)
    if mode == "dir" or mode == "name" then
        if selectAll then
            inputText = t
            selectAll = false
        else
            inputText = inputText .. t
        end
    end
end

function love.keypressed(key)
    local ctrl = love.keyboard.isDown("lctrl", "rctrl")

    if mode == "dir" or mode == "name" then
        if ctrl and key == "a" then
            selectAll = true

        elseif ctrl and key == "c" then
            love.system.setClipboardText(inputText)

        elseif ctrl and key == "v" then
            local clip = love.system.getClipboardText()
            if clip then
                inputText = selectAll and clip or (inputText .. clip)
                selectAll = false
            end

        elseif key == "backspace" then
            inputText = inputText:sub(1, -2)
            selectAll = false

        elseif key == "return" then
            if mode == "dir" then
                saveDir = inputText
                saveDir = saveDir:gsub("[/\\]+$", "")
                inputText = ""
                mode = "name"
                status = "Nome do arquivo (sem extensão)\nENTER = salvar | ESC = cancelar"

            elseif mode == "name" then
                if inputText:match("%S") then
                    fileName = inputText:gsub("[/\\:*?\"<>|]", "_")
                    local path = saveDir .. "/" .. fileName .. ".jimg"

                    local ok, err = pcall(function()
                        jimg.save(
                            path,
                            pixelsData.w,
                            pixelsData.h,
                            4,
                            pixelsData.pixels
                        )
                    end)

                    if ok then
                        status = "Salvo com sucesso:\n" .. path
                        pixelsData = nil
                        mode = "menu"
                    else
                        status = "Erro ao salvar:\n" .. tostring(err)
                    end
                end
            end

        elseif key == "escape" then
            reset()
        end
    
    elseif mode == "viewer" then
        if key == "escape" then
            reset()
        end
    end
end

function love.mousepressed(x, y, btn)
    if mode == "viewer" and btn == 1 then
        if x >= button.x and x <= button.x + button.w and
           y >= button.y and y <= button.y + button.h then
            reset()
        end
    end
end

function love.update(dt)
    cursorBlink = (cursorBlink + dt) % 1
end

function love.draw()
    if mode == "menu" then
        love.graphics.printf(
            "JIMG IMAGE TOOL\n\n" ..
            "• Arraste PNG/JPG → converter\n" ..
            "• Arraste .jimg → abrir\n\n" ..
            status,
            0, 40,
            love.graphics.getWidth(),
            "center"
        )

    elseif mode == "dir" or mode == "name" then
        love.graphics.printf(status, 0, 40, love.graphics.getWidth(), "center")

        love.graphics.rectangle("line", 40, 170, 440, 30)
        
        local displayText = inputText
        local font = love.graphics.getFont()
        local maxWidth = 430
        
        while font:getWidth(displayText) > maxWidth and #displayText > 0 do
            displayText = "..." .. displayText:sub(5)
        end
        
        love.graphics.print(
            displayText .. (cursorBlink < 0.5 and "|" or ""),
            45, 178
        )

    elseif mode == "viewer" then
        love.graphics.draw(image, MARGIN, MARGIN)

        love.graphics.setColor(0.2, 0.2, 0.2)
        love.graphics.rectangle("fill", button.x, button.y, button.w, button.h, 6)
        love.graphics.setColor(1, 1, 1)
        love.graphics.rectangle("line", button.x, button.y, button.w, button.h, 6)
        love.graphics.printf(
            "Voltar",
            button.x,
            button.y + 8,
            button.w,
            "center"
        )
    end
end