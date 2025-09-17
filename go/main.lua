-- package.path = package.path..";"

local Object = require "lib.classic"

local NoPiece = Object:extend()

local Board = Object:extend()

function Board:new(size, colors)
    self.size = size
    self:resetBoard()
end

function Board:resetBoard()
    self.board = {}
    for column = 1, self.size do
        self.board[column] = {}
        for row = 1, self.size do
            self.board[column][row] = NoPiece()
        end
    end
end

function Board:draw()
    love.graphics.setColor(self.colors["Background"])
    love.graphics.rectangle("fill", self.position.x, self.position.y, self.size, self.size)
end

local board

function love.load()
    board = Board(9, {
        Background = {  }
    })
end

function love.update(dt)
end

function love.draw()
end
