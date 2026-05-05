## Data model

**Objective**: Describe the various data entities, the fields they contain and which component(s) they belong to.

We now have to think about what data fields are present in the client. There are two kinds of data on client applications:

### Server-originated data

Data that originates from the server, usually from a database and meant to be seen by multiple people or accessed from multiple different devices. Common examples include user data (name, profile picture) and user-generated data (feed posts, comments).

### Client-only data

Client-only data, also commonly known as UI state, is data that only needs to live on the client and does not have to be sent to the server to be persisted into a database.

Client data can be further broken down into:

- **Data to be persisted**: Data that usually has to be sent to the server and saved into a database for it to be useful. Examples include data the user enters into forms, profile settings, etc.
- **Ephemeral data**: Temporary data that is acceptable to be lost forever when the browser tab is closed. Common examples include form validation state, current navigation tab, whether a section is expanded, etc.

When listing the data fields, it'd be useful to identify what data type that field represents (string/array/number/date/etc.), and whether it's server-originated data or client-only data.

**Example using News Feed**

Here's a basic example of data model for the various entities using the News Feed question.

| Source              | Entity    | Belongs to       | Fields                                                                     |
| ------------------- | --------- | ---------------- | -------------------------------------------------------------------------- |
| Server              | `Post`    | Feed post        | `id`, `created_time`, `content`, `image`, `author` (a `User`), `reactions` |
| Server              | `Feed`    | Feed UI          | `posts` (list of `Post`s), `pagination` (pagination metadata)              |
| Server              | `User`    | Store            | `id`, `name`, `profile_photo_url`                                          |
| User input (client) | `NewPost` | Feed composer UI | `message`, `image`                                                         |

You might be thinking "these feed post data looks just like the schema of a database", and you're right! For certain products, the visible data in the UI closely mirrors data from the database. It's common for apps to load a subset of the server data and keeps them in memory (the store) to be presented. As the user interacts with the app (e.g. scroll down the feed and loads more posts), the store merges new data with existing data.

An example of client data that does not resemble database structure is Notion. In Notion, each [block in a document (heading/paragraph) is stored as separate rows in the database](https://www.notion.com/blog/data-model-behind-notion), with fields pointing to other blocks indicating parent/child relationships. To present the document on the page, the client assembles these individual blocks into a tree structure according to their hierarchical relationship.

Depending on how far you progress along in the question and how the requirements have evolved and grown during the design process, you might need to add more fields. It's a dynamic and iterative process.

In your architecture diagram, you might want to list down these data fields under the component which owns them.
