local nativefs = require("nativefs")

local jimg = {}

local function writeU16(buf, n)
    buf[#buf + 1] = string.char(math.floor(n / 256), n % 256)
end

local function readU16(data, i)
    local a = data:byte(i)
    local b = data:byte(i + 1)
    return a * 256 + b, i + 2
end

local function writeU32(buf, n)
    buf[#buf + 1] = string.char(
        math.floor(n / 16777216) % 256,
        math.floor(n / 65536) % 256,
        math.floor(n / 256) % 256,
        n % 256
    )
end

local function readU32(data, i)
    local a = data:byte(i)
    local b = data:byte(i + 1)
    local c = data:byte(i + 2)
    local d = data:byte(i + 3)
    return a * 16777216 + b * 65536 + c * 256 + d, i + 4
end

function jimg.save(path, w, h, c, pixels)
    local hasAlpha = false
    if c == 4 then
        for i = 4, #pixels, 4 do
            if pixels[i] < 255 then
                hasAlpha = true
                break
            end
        end
    end
    
    local finalChannels = (c == 4 and not hasAlpha) and 3 or c
    local pixelData = {}
    
    if c == 4 and not hasAlpha then
        for i = 1, #pixels, 4 do
            pixelData[#pixelData + 1] = string.char(pixels[i], pixels[i + 1], pixels[i + 2])
        end
    else
        for i = 1, #pixels do
            pixelData[#pixelData + 1] = string.char(pixels[i])
        end
    end
    
    local rawData = table.concat(pixelData)
    local compressed = love.data.compress("string", "zlib", rawData, 9)
    
    local buf = {}
    buf[#buf + 1] = "JIMG"
    writeU16(buf, w)
    writeU16(buf, h)
    buf[#buf + 1] = string.char(finalChannels)
    writeU32(buf, #compressed)
    buf[#buf + 1] = compressed
    
    local content = table.concat(buf)
    
    local success, message = nativefs.write(path, content)
    if not success then
        error("Erro ao salvar arquivo: " .. tostring(message))
    end
end

function jimg.load(path)
    local data, err = nativefs.read(path)
    if not data then
        error("Erro ao ler arquivo: " .. tostring(err))
    end
    
    assert(data:sub(1, 4) == "JIMG", "Formato inválido")
    
    local i = 5
    local w; w, i = readU16(data, i)
    local h; h, i = readU16(data, i)
    local c = data:byte(i)
    i = i + 1
    
    local compressedSize; compressedSize, i = readU32(data, i)
    local compressedData = data:sub(i, i + compressedSize - 1)
    
    local rawData = love.data.decompress("string", "zlib", compressedData)
    
    local pixels = {}
    for j = 1, #rawData do
        pixels[j] = rawData:byte(j)
    end
    
    if c == 3 then
        local pixelsWithAlpha = {}
        for j = 1, #pixels, 3 do
            pixelsWithAlpha[#pixelsWithAlpha + 1] = pixels[j]
            pixelsWithAlpha[#pixelsWithAlpha + 1] = pixels[j + 1]
            pixelsWithAlpha[#pixelsWithAlpha + 1] = pixels[j + 2]
            pixelsWithAlpha[#pixelsWithAlpha + 1] = 255
        end
        return w, h, 4, pixelsWithAlpha
    end
    
    return w, h, c, pixels
end

return jimg