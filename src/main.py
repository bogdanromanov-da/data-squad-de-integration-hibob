import logging

from printify_argparser import create_arg_parser
from dotenv import load_dotenv


def main(args):
    pass


if __name__ == '__main__':
    # TODO: Change description, and after one can add custom options using parser.add_argument()
    parser = create_arg_parser(description="")
    input_args = parser.parse_args()

    logging.getLogger().setLevel(logging.DEBUG if input_args.debug else logging.INFO)

    load_dotenv()

    main(input_args)
