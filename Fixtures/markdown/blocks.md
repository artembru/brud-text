# Heading 1

## Heading 2

### Heading 3

#### Heading 4

##### Heading 5

###### Heading 6

Setext heading 1
================

Setext heading 2
----------------

A paragraph with **bold**, __bold__, *italic*, _italic_, ***bold italic***,
~~strikethrough~~, `inline code`, ``code with ` backtick`` and an escaped \*star\*.
This line ends with two spaces for a hard break.  
And this line follows the break.

Links: [inline](https://example.com), [with title](https://example.com "Title"),
[reference][ref], <https://example.com/autolink> and https://example.com/bare.

[ref]: https://example.com/reference

Images: ![alt text](images/missing.png) and ![remote](https://example.com/a.png "Remote").

## Lists

- First item
- Second item
  - Nested item
    - Deeper item
* Star bullet
+ Plus bullet

1. One
2. Two
   1. Nested ordered
3. Three

7. Starts at seven
8. Eight

- [ ] Open task
- [x] Done task
  - [ ] Nested task

- Loose list item

  with a second paragraph

## Quotes

> A quote.
>
> > A nested quote with **bold**.
>
> - A list in a quote

## Code

```swift
let greeting = "hello"
print(greeting)
```

~~~
Tilde fence without a language
~~~

    indented code block
    second line

## Tables

| Left | Centre | Right |
| :--- | :----: | ----: |
| a | b | c |
| longer cell | `code` | **bold** |

## Other blocks

---

***

<div align="center">An HTML block</div>

Text with a footnote.[^1]

[^1]: The footnote.

Unicode: привет, 日本語, emoji 🙂, combining é, right-to-left שלום.
