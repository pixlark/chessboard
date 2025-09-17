-- package.path = package.path..";"

local Object = require "lib.classic"
local Input = require "lib.Input"
local inspect = require "lib.inspect"
local Vector = require "lib.vector"
local ffi = require "ffi"
local stringbuf = require "string.buffer"

local input

local Piece = Object:extend()

function Piece:new(color)
    self.color = color
end

function Piece:scaleTo(size)
    return size / 320.0
end

function Piece:setToColor()
    if self.color == "White" then
        love.graphics.setColor(1, 1, 1, 1)
    elseif self.color == "Black" then
        love.graphics.setColor(0, 0, 0, 1)
    end
end

local NoPiece = Object:extend()

local PieceLoader = Object:extend()

function PieceLoader:new(pieceSize)
    PieceLoader.super.new(self)
    -- self.imagePath = path
    self.pieceSize = pieceSize
end

function PieceLoader:load()
    -- self.image = love.graphics.newImage(self.imagePath)
    -- local pieceNames = {
    --     White = { "King", "Queen", "Bishop", "Knight", "Rook", "Pawn" },
    --     Black = { "King", "Queen", "Bishop", "Knight", "Rook", "Pawn" },
    -- }
    -- self.pieces = {}
    -- for color, row in pairs(pieceNames) do
    --     self.pieces[color] = {}
    --     for i, piece in ipairs(row) do
    --         local y
    --         if color == "White" then
    --             y = 0
    --         else
    --             y = self.pieceSize.y
    --         end
    --         local x = (i - 1) * self.pieceSize.x

    --         self.pieces[color][piece] = love.graphics.newQuad(x, y, self.pieceSize.x, self.pieceSize.y, self.image)
    --     end
    -- end
end

function PieceLoader:piece(color)
    return Piece(color)
end

function PieceLoader:allPieces()
    local colors = { "White", "Black" }

    local all = {}
    for _, color in ipairs(colors) do
        table.insert(all, self:piece(color))
    end

    return all
end

local pieceLoader

local Interactions = Object:extend()

function Interactions:new()
    self.heldPiece = NoPiece()
    self.spawnColor = "White"
    self.arrowTail = nil
    self.drawingTemporaryArrow = false
end

function Interactions:interacting()
    return self.heldPiece:is(Piece) or self.arrowTail ~= nil
end

function Interactions:spawnPiece(pieceLoader)
    self.heldPiece = pieceLoader:piece(self.spawnColor)
end

function Interactions:startArrow(board)
    if self:interacting() then
        return
    end

    local mx, my = love.mouse.getPosition()
    local square = board:getSquare(Vector(mx, my))
    if square == nil then
        return
    end

    self.arrowTail = square
end

function Interactions:finishArrow(board)
    if not self:interacting() or self.heldPiece:is(Piece) then
        return
    end

    assert(self.arrowTail ~= nil)
    local mx, my = love.mouse.getPosition()
    local square = board:getSquare(Vector(mx, my))
    if square == nil then
        return
    end

    board:addArrow(self.arrowTail, square)
    self.arrowTail = nil
end

function Interactions:takePiece(piece)
    if not self:interacting() then
        self.heldPiece = piece
        return true
    end
    return false
end

function Interactions:returnPiece()
    if self:interacting() and self.heldPiece:is(Piece) then
        local piece = self.heldPiece
        self.heldPiece = NoPiece()
        return piece
    end
    return nil
end

function Interactions:swapColors(pieceLoader)
    if self.spawnColor == "White" then
        self.spawnColor = "Black"
    else
        self.spawnColor = "White"
    end

    if self.heldPiece:is(Piece) then
        self.heldPiece = pieceLoader:piece(self.spawnColor)
    end
end

function Interactions:draw(board)
    if not self.heldPiece:is(NoPiece) then
        assert(self.heldPiece:is(Piece))
        love.graphics.setColor({ 1.0, 1.0, 1.0 })
        local scale = self.heldPiece:scaleTo(board.squareSize)
        local mx, my = love.mouse.getPosition()
        self.heldPiece:setToColor()
        love.graphics.circle("fill", mx, my, board.squareSize / 3)
        -- love.graphics.draw(self.heldPiece.image, self.heldPiece.quad, mx - board.squareSize / 2.0, my - board.squareSize / 2.0, 0.0, scale)
    end
end

function Interactions:startDrawTemporaryArrow(board)
    if self.arrowTail ~= nil then
        local mx, my = love.mouse.getPosition()
        local square = board:getSquare(Vector(mx, my))
        if square ~= nil then
            board:addArrow(self.arrowTail, square)
            self.drawingTemporaryArrow = true
        end
    end
end

function Interactions:endDrawTemporaryArrow(board)
    if self.drawingTemporaryArrow then
        board:undoArrow()
        self.drawingTemporaryArrow = false
    end
end

local interactions

local Board = Object:extend()

function Board:new(dimension, position, size, colors, pieceLoader)
    self.dimension = dimension
    self.position = position
    self.size = size
    self.colors = colors
    -- self.labelSize = labelSize
    self.pieceLoader = pieceLoader
    self.perspective = "White"
    -- self.drawLabels = true

    -- self.labelFont = love.graphics.newFont(labelSize)
    self.squareSize = size / self.dimension

    self:resetPieces()
end

function Board:clearPieces()
    self.board = {}
    self.highlights = {}
    self.arrows = {}
    for rank = self.dimension, 1, -1 do
        self.board[rank] = {}
        self.highlights[rank] = {}
        for file = 1, self.dimension do
            self.board[rank][file] = NoPiece()
            self.highlights[rank][file] = false
        end
    end
end

function Board:resetPieces()
    self:clearPieces()
end

function Board:rotateBoard()
    if self.perspective == "White" then
        self.perspective = "Black"
    else
        self.perspective = "White"
    end
end

function Board:rotateSquare(square)
    if self.perspective == "White" then
        return square
    end

    return { rank = 9 - square.rank, file = 9 - square.file }
end

function Board:select(pos)
    local square = self:getSquare(pos)
    if square == nil then
        return
    end

    if interactions.heldPiece:is(NoPiece) then
        local piece = self.board[square.rank][square.file]
        if piece:is(Piece) then
            if interactions:takePiece(piece) then
                self.board[square.rank][square.file] = NoPiece()
            end
        end
    else
        local placedPiece = interactions:returnPiece()
        if placedPiece == nil then
            return
        end

        local replacingPiece = input:down("shift") and self.board[square.rank][square.file]:is(Piece)
        if replacingPiece then
            interactions:takePiece(self.board[square.rank][square.file])
        end

        self.board[square.rank][square.file] = placedPiece
    end
end

function Board:toggleHighlight(pos)
    local square = self:getSquare(pos)
    if square == nil then
        return
    end

    local highlight = self.highlights[square.rank][square.file]
    self.highlights[square.rank][square.file] = not highlight
end

function Board:delete(pos)
    local square = self:getSquare(pos)
    if square == nil then
        return
    end

    self.board[square.rank][square.file] = NoPiece()
end

function Board:swapColors(pos)
    local square = self:getSquare(pos)
    if square == nil then
        return
    end

    local piece = self.board[square.rank][square.file]
    if piece:is(NoPiece) then
        return
    end

    local color
    if piece.color == "White" then
        color = "Black"
    else
        color = "White"
    end
    self.board[square.rank][square.file] = self.pieceLoader:piece(color)
    interactions:swapColors()
end

function Board:validSquare(square)
    return square.rank >= 1 and square.rank <= self.dimension and square.file >= 1 and square.file <= self.dimension
end

function Board:getSquare(pos)
    local square = (pos - self.position) / self.squareSize
    square = { rank = self.dimension - math.floor(square.y), file = math.floor(square.x) + 1 }
    square = self:rotateSquare(square)

    if self:validSquare(square) then
        return square
    else
        return nil
    end
end

-- function Board:rankLabel(square)
--     return tostring(square.rank)
-- end

-- local UPPERCASE_LABELS = true

-- function Board:fileLabel(square)
--     local label = ({
--         "a", "b", "c", "d", "e", "f", "g", "h"
--     })[square.file]

--     if UPPERCASE_LABELS then
--         return string.upper(label)
--     else
--         return label
--     end
-- end

function Board:addArrow(tail, head)
    table.insert(self.arrows, { tail = tail, head = head })
end

function Board:undoArrow()
    table.remove(self.arrows, #self.arrows)
end

function Board:clearArrows()
    self.arrows = {}
end

function Board:draw()
    love.graphics.setColor(self.colors["Background"])
    love.graphics.rectangle("fill", self.position.x, self.position.y, self.size, self.size)

    for rank = self.dimension, 1, -1 do
        local x = self.squareSize / 2
        local y = self.squareSize / 2 + (rank - 1) * self.squareSize
        local w = (self.dimension - 1) * self.squareSize
        love.graphics.setColor(0, 0, 0, 1)
        love.graphics.setLineWidth(1)
        love.graphics.line(x, y, x + w, y)
    end

    for file = 1, self.dimension do
        local x = self.squareSize / 2 + (file - 1) * self.squareSize
        local y = self.squareSize / 2
        local h = (self.dimension - 1) * self.squareSize
        love.graphics.setColor(0, 0, 0, 1)
        love.graphics.setLineWidth(1)
        love.graphics.line(x, y, x, y + h)
    end

    for rank = self.dimension, 1, -1 do
        for file = 1, self.dimension do
            local square = self:rotateSquare({ rank = rank, file = file })
            local squarePos = self.position + Vector(square.file - 1, self.dimension - square.rank):permul(Vector(self.squareSize, self.squareSize))

            -- Draw square
            -- local isBlackSquare = (rank + file) % 2 == 0
            -- if isBlackSquare then
            --     love.graphics.setColor(self.colors["Black"])
            --     love.graphics.rectangle("fill", squarePos.x, squarePos.y, self.squareSize, self.squareSize)
            -- end

            if self.highlights[rank][file] then
                if isBlackSquare then
                    love.graphics.setColor(self.colors["BlackHighlight"])
                else
                    love.graphics.setColor(self.colors["WhiteHighlight"])
                end
                love.graphics.rectangle("fill", squarePos.x, squarePos.y, self.squareSize, self.squareSize)
            end

            -- -- Draw label
            -- if self.drawLabels then
            --     local labelColor
            --     if isBlackSquare then
            --         labelColor = self.colors["White"]
            --     else
            --         labelColor = self.colors["Black"]
            --     end

            --     love.graphics.setColor(labelColor)
            --     love.graphics.setFont(self.labelFont)

            --     local labelPadding = self.labelSize / 6.0

            --     if square.file == 1 then
            --         local rankLabel = self:rankLabel({ rank = rank, file = file })
            --         love.graphics.print(rankLabel, squarePos.x + labelPadding, squarePos.y + labelPadding)
            --     end
            --     if square.rank == 1 then
            --         local fileLabel = self:fileLabel({ rank = rank, file = file })
            --         love.graphics.print(fileLabel, squarePos.x + labelPadding, squarePos.y + self.squareSize - (self.labelSize + labelPadding))
            --     end
            -- end

            -- Draw piece
            local piece = self.board[rank][file]
            if piece:is(Piece) then
                love.graphics.setColor({ 1.0, 1.0, 1.0 })
                local scale = piece:scaleTo(self.squareSize)
                piece:setToColor()
                love.graphics.circle("fill", squarePos.x + self.squareSize / 2, squarePos.y + self.squareSize / 2, self.squareSize / 3)
                -- love.graphics.draw(piece.image, piece.quad, squarePos.x, squarePos.y, 0.0, scale)
            end
        end
    end

    -- Draw arrows
    for _, arrow in ipairs(self.arrows) do
        local sizeVec = Vector(self.squareSize, self.squareSize)
        local tailSquare = self:rotateSquare(arrow.tail)
        local tailPos = self.position + Vector(tailSquare.file - 1, self.dimension - tailSquare.rank):permul(sizeVec) + (sizeVec / 2.0)
        local headSquare = self:rotateSquare(arrow.head)
        local headPos = self.position + Vector(headSquare.file - 1, self.dimension - headSquare.rank):permul(sizeVec) + (sizeVec / 2.0)

        local dir = (headPos - tailPos):normalized()
        local lineHeadPos = headPos - 25.0 * dir

        love.graphics.setColor(self.colors["Arrow"])
        love.graphics.setLineWidth(10.0)
        love.graphics.line(tailPos.x, tailPos.y, lineHeadPos.x, lineHeadPos.y)

        local arrowBackLeft = (headPos - 25.0 * dir) + 15.0 * Vector(dir.y, -dir.x)
        local arrowBackRight = (headPos - 25.0 * dir) + 15.0 * Vector(-dir.y, dir.x)

        love.graphics.polygon("fill", headPos.x, headPos.y, arrowBackLeft.x, arrowBackLeft.y, arrowBackRight.x, arrowBackRight.y)
    end
end

local board

Popup = Object:extend()

function Popup:new(text, fontSize, width, height, confirmButton, cancelButton)
    self.text = text
    self.font = love.graphics.newFont(fontSize)
    self.smallFont = love.graphics.newFont(math.floor(fontSize * 0.6))
    self.width = width
    self.height = height
    self.confirmButton = confirmButton
    self.cancelButton = cancelButton

    self.isOpen = false
end

function Popup:open()
    self.isOpen = true
end

function Popup:close()
    self.isOpen = false
end

function Popup:draw()
    if not self.isOpen then
        return
    end

    local windowWidth, windowHeight, _ = love.window.getMode()
    local center = Vector(windowWidth, windowHeight) / 2.0

    love.graphics.setColor({ 0.2, 0.2, 0.2 })
    love.graphics.rectangle("fill", center.x - self.width / 2.0, center.y - self.height / 2.0, self.width, self.height)

    love.graphics.setColor({ 1.0, 1.0, 1.0 })

    love.graphics.setFont(self.font)
    local mainYPos = center.y + self.height * (0.2 - 0.5)
    love.graphics.printf(self.text, center.x - self.width / 2.0, mainYPos, self.width, "center")

    local controls = "("..self.confirmButton..") confirm ("..self.cancelButton..") cancel"
    love.graphics.setFont(self.smallFont)
    local controlsYPos = center.y + self.height * (0.65 - 0.5)
    love.graphics.printf(controls, center.x - self.width / 2.0, controlsYPos, self.width, "center")
end

local resetPopup = Popup("Reset the board state?", 24.0, 320.0, 100.0, "r", "esc")
local clearPopup = Popup("Clear the board?", 24.0, 320.0, 100.0, "t", "esc")

Screenshotter = Object:extend()

function Screenshotter:new(filename)
    self.filename = filename
    self.lastScreenshot = nil
end

function Screenshotter:screenshot()
    local function callback(imageData)
        self.lastScreenshot = love.timer.getTime()

        local fileData = imageData:encode("png", self.filename)
        local rawPointer = fileData:getFFIPointer()
        assert(rawPointer ~= nil)

        local dataPointer = ffi.cast("const uint8_t*", rawPointer)
        assert(dataPointer ~= nil)

        local dataBuffer = stringbuf.new()

        dataBuffer:putcdata(dataPointer, fileData:getSize())

        local dataString = dataBuffer:get()
        assert(type(dataString) == "string")

        local fileHandle = io.open(self.filename, "wb")
        if fileHandle ~= nil then
            fileHandle:write(dataString)
            fileHandle:close()
        end

        os.execute("python .\\lib\\copy-image-to-clipboard.py screenshot.png")
    end
    love.graphics.captureScreenshot(callback)
end

function Screenshotter:draw()
    if self.lastScreenshot ~= nil and love.timer.getTime() - self.lastScreenshot < 0.2 then
        love.graphics.clear({ 1.0, 1.0, 1.0 })
    end
end

local screenshotter = Screenshotter("screenshot.png")

local keybinds = {
    select = "mouse1",
    delete = {"mouse2", "q"},
    spawnPiece = "c",
    swapColors = "space",
    rotateBoard = "tab",
    shift = "lshift",
    reset = "r",
    clear = "t",
    cancel = "escape",
    -- toggleLabels = "l",
    screenshot = "g",
    arrow = "mouse1",
    undoArrow = "mouse2",
    clearArrows = "q",
    ctrl = "lctrl",
    shrink = "-",
    grow = "=",
}

function love.load()
    input = Input()
    for action, k in pairs(keybinds) do
        if type(k) == "string" then
            input:bind(k, action)
        else
            assert(type(k) == "table")
            for _, key in ipairs(k) do
                input:bind(key, action)
            end
        end
    end

    pieceLoader = PieceLoader(Vector.new(320, 320))
    pieceLoader:load()

    local startingDimension = 5
    -- local boardSize, boardPosition = getBoardSizeAndPositionForDimension(startingDimension)
    local boardSize = 300
    local boardPosition = Vector(0, 0)
    interactions = Interactions()
    board = Board(
        startingDimension,
        boardPosition,
        boardSize,
        {
            Background = { 193 / 255, 165 / 255, 130 / 255 },
            White = { 0.85, 0.85, 0.85 },
            Black = { 0.45, 0.45, 0.45 },
            WhiteHighlight = { 0, 0, 0 },
            BlackHighlight = { 1, 1, 1 },
            Arrow = { 0.8, 0.4, 0.4, 0.75 },
        },
        pieceLoader
    )

    love.window.setMode(board.squareSize * board.dimension, board.squareSize * board.dimension)
end

function love.update(dt)
    if input:pressed("screenshot") then
        screenshotter:screenshot()
    end

    -- if input:pressed("toggleLabels") then
    --     board.drawLabels = not board.drawLabels
    -- end

    if input:pressed("reset") then
        if resetPopup.isOpen then
            resetPopup:close()
            board:resetPieces()
        elseif input:down("shift") and not clearPopup.isOpen then
            resetPopup:open()
        end
    end

    if input:pressed("clear") then
        if clearPopup.isOpen then
            clearPopup:close()
            board:clearPieces()
        elseif input:down("shift") and not resetPopup.isOpen then
            clearPopup:open()
        end
    end

    if input:pressed("cancel") then
        if resetPopup.isOpen then
            resetPopup:close()
        end
        if clearPopup.isOpen then
            clearPopup:close()
        end
        if interactions.heldPiece:is(Piece) then
            interactions.heldPiece = NoPiece()
        end
        if interactions.arrowTail ~= nil then
            interactions.arrowTail = nil
        end
    end

    if input:pressed("rotateBoard") then
        board:rotateBoard()
    end

    if input:pressed("swapColors") then
        if interactions.heldPiece:is(Piece) then
            interactions:swapColors(pieceLoader)
        else
            local mx, my = love.mouse.getPosition()
            board:swapColors(Vector(mx, my))
        end
    end

    if input:down("ctrl") and input:pressed("arrow") then
        if interactions.arrowTail == nil then
            interactions:startArrow(board)
        else
            interactions:finishArrow(board)
        end
    elseif input:pressed("select") or input:pressed("arrow") then
        if interactions:interacting() and interactions.arrowTail ~= nil then
            interactions:finishArrow(board)
        else
            local mx, my = love.mouse.getPosition()
            if input:down("shift") then
                board:toggleHighlight(Vector(mx, my))
            -- else
            --     board:select(Vector(mx, my))
            else
                local square = board:getSquare(Vector(mx, my))
                if not board.board[square.rank][square.file]:is(NoPiece) then
                    board:delete(Vector(mx, my))
                else
                    interactions:spawnPiece(pieceLoader)
                    board:select(Vector(mx, my))
                end
            end
        end
    end

    if input:down("ctrl") then
        if input:pressed("undoArrow") then
            board:undoArrow()
        elseif input:pressed("clearArrows") then
            board:clearArrows()
        end
    elseif input:pressed("delete") then
        if interactions.heldPiece:is(Piece) then
            interactions:returnPiece()
        else
            local mx, my = love.mouse.getPosition()
            board:delete(Vector(mx, my))
        end
    end

    -- for spawnAction, pieceKind in pairs(spawnActions) do
    --     if input:pressed(spawnAction) then
    --         interactions:spawnPiece(pieceLoader, pieceKind)
    --     end
    -- end

    if input:pressed("spawnPiece") then
        interactions:spawnPiece(pieceLoader)
    end

    if input:pressed("shrink") or input:pressed("grow") then
        if input:pressed("shrink") then
            board.dimension = board.dimension - 1
        elseif input:pressed("grow") then
            board.dimension = board.dimension + 1
        end
        -- local newSize, newPosition = getBoardSizeAndPositionForDimension(board.dimension)
        -- board.size = newSize
        -- board.position = newPosition
        board:clearPieces()
        love.window.setMode(board.squareSize * board.dimension, board.squareSize * board.dimension)
        board.size = board.squareSize * board.dimension
    end

    input:update()
end

function love.draw()
    love.graphics.clear({ 0.5, 0.5, 0.5 })

    interactions:startDrawTemporaryArrow(board)
    board:draw()
    interactions:endDrawTemporaryArrow(board)

    interactions:draw(board)
    resetPopup:draw()
    clearPopup:draw()
    screenshotter:draw()
end
