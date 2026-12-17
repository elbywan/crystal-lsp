require "./spec_helper"
require "../src/server"

# Dummy struct to test the server
struct Controller
end

def write_message(io : IO, string : String)
  io << "Content-Length:#{string.to_slice.size}\r\n\r\n"
  io << string
  Fiber.yield
end

def read_message(io : IO)
  Fiber.yield
  length = io.read_line[15..].to_i
  io.read_line
  io.read_string(length)
end

class LSP::Server
  def self.read_after_stack_value(io : IO, value : Int32)
    fill_stack(value)
    read(io)
  end

  @[NoInline]
  private def self.fill_stack(value : Int32)
    StaticArray(Int32, 4096).new(value).sum(0_i64)
  end
end

describe LSP::Server do
  it "can handle a basic handshake and shutdown" do
    input = IO::Stapled.new(*IO.pipe)
    output = IO::Stapled.new(*IO.pipe)
    server = LSP::Server.new(input, output)
    # ::Log.setup(:debug, ::Log::IOBackend.new(STDOUT))

    spawn do
      server.start(Controller.new)
    end
    Fiber.yield

    write_message(input, %({"jsonrpc":"2.0","id":0,"method":"initialize","params":{"processId":62731,"clientInfo":{"name":"vscode","version":"1.50.1"},"rootPath":"/Users/elbywan/Programmation/crystal-experiments/test-compiler","rootUri":"file:///Users/elbywan/Programmation/crystal-experiments/test-compiler","capabilities":{"workspace":{"applyEdit":true,"workspaceEdit":{"documentChanges":true,"resourceOperations":["create","rename","delete"],"failureHandling":"textOnlyTransactional"},"didChangeConfiguration":{"dynamicRegistration":true},"didChangeWatchedFiles":{"dynamicRegistration":true},"symbol":{"dynamicRegistration":true,"symbolKind":{"valueSet":[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26]}},"executeCommand":{"dynamicRegistration":true},"configuration":true,"workspaceFolders":true},"textDocument":{"publishDiagnostics":{"relatedInformation":true,"versionSupport":false,"tagSupport":{"valueSet":[1,2]}},"synchronization":{"dynamicRegistration":true,"willSave":true,"willSaveWaitUntil":true,"didSave":true},"completion":{"dynamicRegistration":true,"contextSupport":true,"completionItem":{"snippetSupport":true,"commitCharactersSupport":true,"documentationFormat":["markdown","plaintext"],"deprecatedSupport":true,"preselectSupport":true,"tagSupport":{"valueSet":[1]}},"completionItemKind":{"valueSet":[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25]}},"hover":{"dynamicRegistration":true,"contentFormat":["markdown","plaintext"]},"signatureHelp":{"dynamicRegistration":true,"signatureInformation":{"documentationFormat":["markdown","plaintext"],"parameterInformation":{"labelOffsetSupport":true}},"contextSupport":true},"definition":{"dynamicRegistration":true,"linkSupport":true},"references":{"dynamicRegistration":true},"documentHighlight":{"dynamicRegistration":true},"documentSymbol":{"dynamicRegistration":true,"symbolKind":{"valueSet":[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26]},"hierarchicalDocumentSymbolSupport":true},"codeAction":{"dynamicRegistration":true,"isPreferredSupport":true,"codeActionLiteralSupport":{"codeActionKind":{"valueSet":["","quickfix","refactor","refactor.extract","refactor.inline","refactor.rewrite","source","source.organizeImports"]}}},"codeLens":{"dynamicRegistration":true},"formatting":{"dynamicRegistration":true},"rangeFormatting":{"dynamicRegistration":true},"onTypeFormatting":{"dynamicRegistration":true},"rename":{"dynamicRegistration":true,"prepareSupport":true},"documentLink":{"dynamicRegistration":true,"tooltipSupport":true},"typeDefinition":{"dynamicRegistration":true,"linkSupport":true},"implementation":{"dynamicRegistration":true,"linkSupport":true},"colorProvider":{"dynamicRegistration":true},"foldingRange":{"dynamicRegistration":true,"rangeLimit":5000,"lineFoldingOnly":true},"declaration":{"dynamicRegistration":true,"linkSupport":true},"selectionRange":{"dynamicRegistration":true}},"window":{"workDoneProgress":true}},"trace":"off","workspaceFolders":[{"uri":"file:///Users/elbywan/Programmation/crystal-experiments/test-compiler","name":"test-compiler"}]}}))
    read_message(output).should eq %({"jsonrpc":"2.0","id":0,"result":{"capabilities":{"textDocumentSync":2}}})
    write_message(input, %({"jsonrpc":"2.0","id":1,"method":"initialized","params":{}}))
    read_message(output).should eq %({"jsonrpc":"2.0","id":1,"result":null})
    write_message(input, %({"jsonrpc":"2.0","id":2,"method":"shutdown","params":null}))
    read_message(output).should eq %({"jsonrpc":"2.0","id":2,"result":null})
  rescue e
    input.try { |io| write_message(io, %({"jsonrpc":"2.0","id":999,"method":"exit","params":{}})) }
    raise e
  ensure
    input.try &.close
    output.try &.close
  end

  {0, -1, 1}.each do |value|
    it "raises an IO error at the end of input (stack filled with #{value})" do
      expect_raises(IO::EOFError) do
        LSP::Server.read_after_stack_value(IO::Memory.new, value)
      end
    end

    it "rejects a message without a length (stack filled with #{value})" do
      expect_raises(Exception, "Content-Length is mandatory") do
        LSP::Server.read_after_stack_value(IO::Memory.new("\r\n"), value)
      end
    end
  end
end
