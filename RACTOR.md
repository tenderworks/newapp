# Ruby Ractors

Ractors are an actor style parallelism pattern for Ruby.
Ractors communicate via "ports" which are a type of mailbox.
Every Ractor has a default port or mailbox, and you can access it like this:

```ruby
Ractor.current.default_port
```

Any Ractor can write to a port, but only the Ractor that created the port can read from it.
Since any Ractor can write to the default port of another Ractor, it is useful to create ports as channels.
You can create a new port like this:

```ruby
port = Ractor::Port.new
```

The Ractor that created the port can read from it like this:

```ruby
port.receive
```

Other Ractors can write to the port like this:

```ruby
port << message`
```

You can make objects deeply frozen and shareable by using Ractor.make_shareable.
Procs are difficult to make shareable because they can mutate the captured environment.
If their captured environment is completely immutable, you can call `make_shareable` on them.
Sometimes it's hard to make a proc shareable because the `self` it references isn't shareable.
If you don't need to refer to `self` in the proc, you can use Ractor.shareable_proc.
